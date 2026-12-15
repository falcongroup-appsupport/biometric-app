enum VerificationStage {
  idle,
  detectingFace,
  passiveLiveness,
  activeLiveness,
  finalPassiveLiveness,
  faceContinuity,
  recognizingEmployee,
  verified,
  failed,
  cancelled,
}

extension VerificationStageExtension
on VerificationStage {

  String get label {
    switch (this) {
      case VerificationStage.idle:
        return 'Ready for verification';

      case VerificationStage.detectingFace:
        return 'Detecting face';

      case VerificationStage.passiveLiveness:
        return 'Checking face authenticity';

      case VerificationStage.activeLiveness:
        return 'Complete the movement challenge';

      case VerificationStage.finalPassiveLiveness:
        return 'Final liveness verification';

      case VerificationStage.faceContinuity:
        return 'Validating face continuity';

      case VerificationStage.recognizingEmployee:
        return 'Identifying employee';

      case VerificationStage.verified:
        return 'Employee verified';

      case VerificationStage.failed:
        return 'Verification failed';

      case VerificationStage.cancelled:
        return 'Verification cancelled';
    }
  }
}