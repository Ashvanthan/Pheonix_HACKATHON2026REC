import 'enums.dart';
import 'json_utils.dart';

/// One row from `/api/v1/alerts`.
///
/// Alerts originate from all three agents, so [agentType] decides which screen
/// the alert links to and [recommendationCode] supplies the localized action.
class Alert {
  const Alert({
    required this.id,
    required this.agentType,
    required this.severity,
    required this.recommendationCode,
    required this.createdAt,
    this.title,
    this.message,
    this.isRead = false,
  });

  final String id;
  final AgentType agentType;
  final AlertSeverity severity;
  final RecommendationCode recommendationCode;
  final DateTime? createdAt;

  /// Backend-supplied copy. Optional: when absent the UI falls back to the
  /// localized text for [recommendationCode], which keeps Tamil working even if
  /// the backend only writes English.
  final String? title;
  final String? message;

  final bool isRead;

  factory Alert.fromJson(Map<String, dynamic> json) {
    return Alert(
      id: asString(json['id']),
      agentType: AgentType.fromWire(asStringOrNull(json['agent_type'])),
      severity: AlertSeverity.fromWire(asStringOrNull(json['severity'])),
      recommendationCode:
          RecommendationCode.fromWire(asStringOrNull(json['recommendation_code'])),
      createdAt: asDateTimeOrNull(json['created_at'] ?? json['timestamp']),
      title: asStringOrNull(json['title']),
      message: asStringOrNull(json['message']),
      isRead: asBool(json['is_read']),
    );
  }

  Alert copyWith({bool? isRead}) => Alert(
        id: id,
        agentType: agentType,
        severity: severity,
        recommendationCode: recommendationCode,
        createdAt: createdAt,
        title: title,
        message: message,
        isRead: isRead ?? this.isRead,
      );
}
