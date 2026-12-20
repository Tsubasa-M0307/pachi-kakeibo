import 'package:flutter/material.dart';

/// 収支の色(プラス=青、マイナス=赤、ゼロ=標準色)。パチンコ収支表の慣習に合わせる。
Color? amountColor(num amount) {
  if (amount > 0) return Colors.blue.shade700;
  if (amount < 0) return Colors.red.shade700;
  return null;
}
