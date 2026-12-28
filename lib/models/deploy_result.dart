/// Parses a value the server may send as a JSON object, a list, a number
/// or a plain string into a display string. Empty for null.
String _text(dynamic value) {
  if (value == null) return '';
  if (value is Map) {
    final en = value['en'];
    if (en != null) return '$en';
    return value.values.map(_text).where((e) => e.isNotEmpty).join(', ');
  }
  if (value is List) return value.map(_text).where((e) => e.isNotEmpty).join(', ');
  return '$value';
}

/// The result of one deploy run: the agentjob the deployments server
/// produced when it ran the deploy scenario, plus the scenario's last
/// response when it reported one.
class DeployResult {
  final String jobId;
  final String jobName;
  final String scenarioId;

  /// The job status: `new`, `running`, `complete` or `error`.
  final String status;
  final String errorDetails;
  final String startDate;
  final String endDate;
  final String userRequest;

  /// The scenario's last response, shown to the user as the deploy outcome.
  final String lastResponse;

  const DeployResult({
    required this.jobId,
    required this.jobName,
    required this.scenarioId,
    required this.status,
    required this.errorDetails,
    required this.startDate,
    required this.endDate,
    required this.userRequest,
    required this.lastResponse,
  });

  factory DeployResult.fromJson(Map<String, dynamic> json) {
    return DeployResult(
      jobId: _text(json['id']),
      jobName: _text(json['name']),
      scenarioId: _text(json['automationscenario']),
      status: _text(json['status']),
      errorDetails: _text(json['errordetails']),
      startDate: _text(json['startdate']),
      endDate: _text(json['enddate']),
      userRequest: _text(json['userrequest']),
      lastResponse: _text(json['lastresponse']),
    );
  }

  /// True when the scenario finished without an error job.
  bool get succeeded => status == 'complete' && errorDetails.isEmpty;

  /// The message to show: the scenario's last response, else the job's
  /// error details, else a plain status line.
  String get message {
    if (lastResponse.isNotEmpty) return lastResponse;
    if (errorDetails.isNotEmpty) return errorDetails;
    if (status.isNotEmpty) return 'Job $status';
    return 'No response from the scenario';
  }
}
