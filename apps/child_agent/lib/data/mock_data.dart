/// Mock data for the child-agent UI, ported from the reference `data.ts`
/// in the childapp-UI React repo.
///
/// In production these would be fetched from the backend or computed by the
/// on-device moderation pipeline. For now they are hardcoded to match the
/// reference design exactly.
import '../models/child.dart';
import '../models/faq.dart';
import '../models/monitored_app.dart';
import '../models/safety_notification.dart';

/// The child whose device this agent runs on.
const Child child = Child(
  name: 'Alex',
  avatarInitials: 'A',
  age: 12,
  parentName: 'Sarah (Mom)',
  connectionStatus: 'Connected',
  deviceName: "Alex's Android",
  lastSync: '5 minutes ago',
);

/// Apps that GuardianLens monitors on this device.
final List<MonitoredApp> monitoredApps = [
  MonitoredApp(
    id: 'youtube',
    name: 'YouTube',
    description: 'Video and content platform',
    icon: 'video',
    iconColor: '#D93030',
    iconBg: '#FCE3E3',
  ),
  MonitoredApp(
    id: 'discord',
    name: 'Discord',
    description: 'Messages and communities',
    icon: 'message',
    iconColor: '#252523',
    iconBg: '#E6E6EE',
  ),
  MonitoredApp(
    id: 'browser',
    name: 'Browser',
    description: 'Web browsing activity',
    icon: 'globe',
    iconColor: '#1D9E75',
    iconBg: '#E7F5EE',
  ),
  MonitoredApp(
    id: 'instagram',
    name: 'Instagram',
    description: 'Photos, reels, and messages',
    icon: 'camera',
    iconColor: '#C15E14',
    iconBg: '#FCE8D8',
  ),
];

/// Recent safety notifications (mock data).
final List<SafetyNotification> safetyNotifications = [
  SafetyNotification(
    id: 'n1',
    app: 'YouTube',
    category: 'Visual content',
    title: 'Potentially inappropriate visual content detected',
    explanation:
        'GuardianLens noticed a video that may contain content not suitable for your age. Nothing was saved or shared — only this note was created.',
    nextStep:
        'If something felt uncomfortable, it is always okay to close the app and tell a parent about it.',
    time: '3:45 PM',
    date: 'Today',
    severity: 'high',
    icon: 'video',
    severityColor: '#D93030',
    severityBg: '#FCE3E3',
  ),
  SafetyNotification(
    id: 'n2',
    app: 'Discord',
    category: 'Language',
    title: 'Potentially harmful language detected',
    explanation:
        'A message in one of your chats included words that can be hurtful. GuardianLens flagged it so an adult can help if needed.',
    nextStep:
        'You can step away from the conversation for a while. Talking to a parent always helps.',
    time: '1:15 PM',
    date: 'Today',
    severity: 'medium',
    icon: 'message',
    severityColor: '#C15E14',
    severityBg: '#FCE8D8',
  ),
  SafetyNotification(
    id: 'n3',
    app: 'Browser',
    category: 'Activity',
    title: 'Late night browsing reminder',
    explanation:
        'Your device was used a little past bedtime yesterday. This is just a gentle reminder, not a warning.',
    nextStep:
        'Try winding down a few minutes earlier tonight. Good rest makes everything better.',
    time: '8:30 PM',
    date: 'Yesterday',
    severity: 'low',
    icon: 'globe',
    severityColor: '#8D8A99',
    severityBg: '#F0EEF7',
  ),
];

/// FAQ entries shown on the Settings screen.
final List<FAQ> faqs = [
  FAQ(
    question: 'What does GuardianLens watch for?',
    answer:
        'GuardianLens looks out for things like inappropriate videos, hurtful messages, and risky websites, so a parent can help when something feels wrong.',
  ),
  FAQ(
    question: 'Are my private messages shared with my parents?',
    answer:
        'No. GuardianLens never shows your conversations or screen to anyone. If something risky is detected, your parent only sees a short safety note.',
  ),
  FAQ(
    question: 'What happens when something is flagged?',
    answer:
        'You will see a friendly warning on your screen, and your parent gets a notification. Together you can decide what to do next.',
  ),
];