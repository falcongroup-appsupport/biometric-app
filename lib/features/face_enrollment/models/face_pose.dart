enum FacePose {
  front,
  right,
  left,
}

extension FacePoseExtension on FacePose {
  String get label {
    switch (this) {
      case FacePose.front:
        return 'Look naturally towards the screen';

      case FacePose.right:
        return 'Turn slightly right';

      case FacePose.left:
        return 'Turn slightly left';
    }
  }
}