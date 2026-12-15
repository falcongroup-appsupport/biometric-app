
enum LivenessChallenge {

  blink,

  turnLeft,

  turnRight;

  String get label {

    switch (this) {

      case LivenessChallenge.blink:
        return 'Blink your eyes';

      case LivenessChallenge.turnLeft:
        return 'Turn your head left';

      case LivenessChallenge.turnRight:
        return 'Turn your head right';
    }
  }

  String get apiValue {

    switch (this) {

      case LivenessChallenge.blink:
        return 'BLINK';

      case LivenessChallenge.turnLeft:
        return 'TURN_LEFT';

      case LivenessChallenge.turnRight:
        return 'TURN_RIGHT';
    }
  }
}
