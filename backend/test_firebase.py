import os
from dotenv import load_dotenv
import firebase_admin
from firebase_admin import credentials, firestore

# Load .env
load_dotenv()

PROJECT_ID = os.getenv("FIREBASE_PROJECT_ID")
CREDENTIALS_PATH = os.getenv("FIREBASE_CREDENTIALS_PATH")

print("===================================")
print(" Firebase Connectivity Test")
print("===================================")

print(f"Project ID       : {PROJECT_ID}")
print(f"Credentials Path : {CREDENTIALS_PATH}")

# Check environment variables
if not PROJECT_ID:
    raise ValueError("FIREBASE_PROJECT_ID is missing from .env")

if not CREDENTIALS_PATH:
    raise ValueError("FIREBASE_CREDENTIALS_PATH is missing from .env")

# Check credential file
if not os.path.exists(CREDENTIALS_PATH):
    raise FileNotFoundError(
        f"Firebase credential file not found: {CREDENTIALS_PATH}"
    )

print("\n[1] Credential file found")

# Initialize Firebase
cred = credentials.Certificate(CREDENTIALS_PATH)

firebase_admin.initialize_app(
    cred,
    {
        "projectId": PROJECT_ID
    }
)

print("[2] Firebase Admin SDK initialized")

# Connect to Firestore
db = firestore.client()

print("[3] Firestore client created")

# Make a read request
collections = list(db.collections())

print("[4] Successfully connected to Firebase!")

print("\nCollections found:")

if collections:
    for collection in collections:
        print(f"   - {collection.id}")
else:
    print("   No collections found yet.")

print("\n===================================")
print(" FIREBASE CONNECTION SUCCESSFUL")
print("===================================")