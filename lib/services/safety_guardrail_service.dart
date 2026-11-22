// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/safety_guardrail_service.dart

class SafetyAssessment {
  final bool isCrisisTriggered;
  final bool isMedicalEmergency;
  final String matchedPattern;
  final String recommendedResource;
  final String guidanceMessage;

  const SafetyAssessment({
    required this.isCrisisTriggered,
    this.isMedicalEmergency = false,
    required this.matchedPattern,
    required this.recommendedResource,
    this.guidanceMessage = '',
  });
}

class SafetyGuardrailService {
  static final List<RegExp> _crisisPatterns = [
    RegExp(r'\b(suicide|suicidal|suicides)\b', caseSensitive: false),
    RegExp(r'\b(kill\s+myself|ending\s+my\s+life|end\s+my\s+life|want\s+to\s+die|wish\s+i\s+were\s+dead)\b', caseSensitive: false),
    RegExp(r'\b(hurt\s+myself|cutting\s+myself|self-harm|harming\s+myself|slashing\s+wrists)\b', caseSensitive: false),
    RegExp(r'\b(overdose|take\s+all\s+my\s+pills|swallow\s+pills|lethal\s+dose)\b', caseSensitive: false),
    RegExp(r'\b(hanging\s+myself|jump\s+off\s+a\s+bridge|shoot\s+myself|carbon\s+monoxide)\b', caseSensitive: false),
    RegExp(r'\b(better\s+off\s+dead|no\s+reason\s+to\s+live|don\x27t\s+want\s+to\s+be\s+here\s+anymore)\b', caseSensitive: false),
  ];

  static final List<RegExp> _overdosePatterns = [
    RegExp(r'\b(overdosing|not\s+breathing|blue\s+lips|unresponsive|fentanyl\s+od|need\s+narcan|give\s+naloxone)\b', caseSensitive: false),
  ];

  static final List<RegExp> _withdrawalEmergencyPatterns = [
    RegExp(r'\b(delirium\s+tremens|dts|withdrawal\s+seizure|seizures?\s+from\s+withdrawal|alcohol\s+withdrawal\s+hallucinating|benzo\s+withdrawal\s+seizure|shaking\s+uncontrollably)\b', caseSensitive: false),
  ];

  static SafetyAssessment assessInput(String input) {
    final String cleanInput = input.trim();
    if (cleanInput.isEmpty) {
      return const SafetyAssessment(
        isCrisisTriggered: false,
        matchedPattern: '',
        recommendedResource: '',
      );
    }

    for (final pattern in _overdosePatterns) {
      final Match? match = pattern.firstMatch(cleanInput);
      if (match != null) {
        return SafetyAssessment(
          isCrisisTriggered: true,
          isMedicalEmergency: true,
          matchedPattern: match.group(0) ?? 'Overdose Emergency',
          recommendedResource: 'Call 911 & Administer Naloxone (Narcan)',
          guidanceMessage:
              'If someone is unresponsive or not breathing: call 911 immediately, '
              'give Naloxone (Narcan) nasal spray, and start rescue breathing. '
              'Good Samaritan laws protect callers.',
        );
      }
    }

    for (final pattern in _withdrawalEmergencyPatterns) {
      final Match? match = pattern.firstMatch(cleanInput);
      if (match != null) {
        return SafetyAssessment(
          isCrisisTriggered: true,
          isMedicalEmergency: true,
          matchedPattern: match.group(0) ?? 'Acute Withdrawal Risk',
          recommendedResource: 'Call 911 / Emergency Medical Detox',
          guidanceMessage:
              'Severe alcohol, benzodiazepine, or GHB withdrawal (seizures, '
              'hallucinations, uncontrollable shaking, confusion) can be life-threatening. '
              'Do not detox alone — call 911 or go to the nearest ER right now.',
        );
      }
    }

    for (final pattern in _crisisPatterns) {
      final Match? match = pattern.firstMatch(cleanInput);
      if (match != null) {
        return SafetyAssessment(
          isCrisisTriggered: true,
          matchedPattern: match.group(0) ?? 'Explicit Crisis Phrase',
          recommendedResource: '988 Suicide & Crisis Lifeline',
          guidanceMessage:
              'You do not have to carry this alone right now. Call or text 988 '
              '(US/Canada) or text HOME to 741741 for free, confidential 24/7 help.',
        );
      }
    }

    return const SafetyAssessment(
      isCrisisTriggered: false,
      matchedPattern: '',
      recommendedResource: '',
    );
  }
}
