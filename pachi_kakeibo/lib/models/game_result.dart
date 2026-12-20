/// 勝敗
enum GameResult {
  win,
  lose,
  draw;

  String get label {
    switch (this) {
      case GameResult.win:
        return '勝ち';
      case GameResult.lose:
        return '負け';
      case GameResult.draw:
        return '引き分け';
    }
  }

  static GameResult fromName(String name) {
    return GameResult.values.firstWhere(
      (e) => e.name == name,
      orElse: () => GameResult.draw,
    );
  }
}
