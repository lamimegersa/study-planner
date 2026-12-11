import 'package:flutter/material.dart';

class CodeSyntaxHighlighter {
  CodeSyntaxHighlighter._();

  static final RegExp _tokenRegex = RegExp(
    r'(\/\/.*$|#.*$|\/\*[\s\S]*?\*\/|'
    r'"(?:\\.|[^"\\])*"|'
    r"'(?:\\.|[^'\\])*'|"
    r'`(?:\\.|[^`\\])*`|'
    r'\b(?:import|export|from|package|using|include|define|class|struct|enum|interface|type|extends|implements|with|mixin|abstract|sealed|final|const|let|var|val|mut|fn|func|function|def|void|async|await|return|if|else|elif|switch|case|default|match|for|while|do|break|continue|in|of|try|catch|finally|throw|throws|new|this|self|super|true|false|null|nil|None|True|False|public|private|protected|static|override|virtual|pub|go|defer|select|chan|range|yield|sizeof|typedef|namespace|template|typename|int|double|float|bool|boolean|String|string|char|usize|i32|i64|f64)\b|'
    r'\b\d+(?:\.\d+)?\b)',
    multiLine: true,
  );

  static TextSpan highlight(String source, {required bool isDark}) {
    final baseColor = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B);
    final commentColor = isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    final stringColor = isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857);
    final keywordColor = isDark ? const Color(0xFFA5B4FC) : const Color(0xFF4338CA);
    final numberColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);

    final spans = <TextSpan>[];
    var cursor = 0;

    for (final match in _tokenRegex.allMatches(source)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: source.substring(cursor, match.start)));
      }
      final tok = match.group(0)!;
      Color color = keywordColor;
      var fontStyle = FontStyle.normal;
      var fontWeight = FontWeight.w500;

      if (tok.startsWith('//') || tok.startsWith('#') || tok.startsWith('/*')) {
        color = commentColor;
        fontStyle = FontStyle.italic;
        fontWeight = FontWeight.w400;
      } else if (tok.startsWith('"') || tok.startsWith("'") || tok.startsWith('`')) {
        color = stringColor;
        fontWeight = FontWeight.w400;
      } else if (RegExp(r'^\d').hasMatch(tok)) {
        color = numberColor;
        fontWeight = FontWeight.w600;
      }

      spans.add(
        TextSpan(
          text: tok,
          style: TextStyle(color: color, fontStyle: fontStyle, fontWeight: fontWeight),
        ),
      );
      cursor = match.end;
    }

    if (cursor < source.length) {
      spans.add(TextSpan(text: source.substring(cursor)));
    }

    return TextSpan(
      style: TextStyle(
        fontFamily: 'monospace',
        fontSize: 13,
        height: 1.55,
        color: baseColor,
      ),
      children: spans,
    );
  }
}
