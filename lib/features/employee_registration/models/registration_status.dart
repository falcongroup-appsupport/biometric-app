enum RegistrationStatus { draft, pendingApproval, approved, rejected, inactive }

extension RegistrationStatusExtension on RegistrationStatus {
  String get label {
    switch (this) {
      case RegistrationStatus.draft:
        return 'Draft';

      case RegistrationStatus.pendingApproval:
        return 'Pending Approval';

      case RegistrationStatus.approved:
        return 'Approved';

      case RegistrationStatus.rejected:
        return 'Rejected';

      case RegistrationStatus.inactive:
        return 'Inactive';
    }
  }

  String get apiValue {
    switch (this) {
      case RegistrationStatus.draft:
        return 'DRAFT';

      case RegistrationStatus.pendingApproval:
        return 'PENDING_APPROVAL';

      case RegistrationStatus.approved:
        return 'APPROVED';

      case RegistrationStatus.rejected:
        return 'REJECTED';

      case RegistrationStatus.inactive:
        return 'INACTIVE';
    }
  }

  bool get isApproved => this == RegistrationStatus.approved;
}

RegistrationStatus registrationStatusFromJson(String value) {
  switch (value) {
    case 'DRAFT':
      return RegistrationStatus.draft;

    case 'PENDING_APPROVAL':
      return RegistrationStatus.pendingApproval;

    case 'APPROVED':
      return RegistrationStatus.approved;

    case 'REJECTED':
      return RegistrationStatus.rejected;

    case 'INACTIVE':
      return RegistrationStatus.inactive;

    default:
      throw FormatException('Unknown registration status: $value');
  }
}
