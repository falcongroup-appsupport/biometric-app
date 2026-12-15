
class EmployeeMatchScore {
  final String employeeCode;

  final double similarity;

  final String matchedPose;

  final int comparedTemplates;

  const EmployeeMatchScore({
    required this.employeeCode,
    required this.similarity,
    required this.matchedPose,
    required this.comparedTemplates,
  });
}
