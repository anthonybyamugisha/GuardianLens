/// A frequently asked question and answer pair.
///
/// Mirrors the FAQ entries from the reference `data.ts` in the
/// childapp-UI React repo.
class FAQ {
  const FAQ({
    required this.question,
    required this.answer,
  });

  factory FAQ.fromJson(Map<String, dynamic> json) => FAQ(
        question: json['question'] as String,
        answer: json['answer'] as String,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'question': question,
        'answer': answer,
      };

  final String question;
  final String answer;
}