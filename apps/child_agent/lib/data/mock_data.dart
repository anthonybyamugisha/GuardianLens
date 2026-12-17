import '../models/faq.dart';

/// FAQ entries shown on the Settings screen.
final List<FAQ> faqs = [
  FAQ(
    question: 'What does GuardianLens watch for?',
    answer: 'GuardianLens looks out for things like inappropriate videos, hurtful messages, and risky websites, so a parent can help when something feels wrong.',
  ),
  FAQ(
    question: 'Are my private messages shared with my parents?',
    answer: 'No. GuardianLens never shows your conversations or screen to anyone. If something risky is detected, your parent only sees a short safety note.',
  ),
  FAQ(
    question: 'What happens when something is flagged?',
    answer: 'You will see a friendly warning on your screen, and your parent gets a notification. Together you can decide what to do next.',
  ),
];
