// lib/screens/harm_reduction_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';

import '../core/resources/external_launch_helper.dart';

/// 100% offline clinical harm-reduction & medical-safety reference for
/// chemical dependency: Naloxone/overdose rescue, alcohol/benzo/GHB withdrawal
/// emergency triage, PAWS timeline, MAT overview, and SUD glossary.
class HarmReductionScreen extends StatelessWidget {
  const HarmReductionScreen({super.key});

  static Widget _sectionCard(
    BuildContext context, {
    required IconData icon,
    required Color accent,
    required String title,
    required List<String> bullets,
    Widget? footer,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final b in bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
                  Expanded(
                    child: Text(
                      b,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (footer != null) ...[
            const SizedBox(height: 10),
            footer,
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainer,
        title: Text(
          'Harm Reduction & Safety Guide',
          style: TextStyle(color: scheme.onSurface),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _sectionCard(
            context,
            icon: Icons.medical_services_outlined,
            accent: scheme.error,
            title: 'Suspected Overdose & Naloxone (Narcan) Rescue',
            bullets: const [
              'Call 911 immediately — Good Samaritan laws in Minnesota and most US states protect callers seeking overdose aid.',
              'Check response: shout their name and firmly rub the center of their chest (sternum rub). Look for slow, shallow, snoring, or stopped breathing, or blue/gray lips/nails.',
              'Administer Naloxone: tilt head back, insert nozzle into one nostril, press plunger firmly. No injection or medical training required.',
              'Support breathing: give 1 rescue breath every 5 seconds if trained, or follow 911 dispatcher hands-only instructions.',
              'If no response after 2-3 minutes, give a SECOND dose of Naloxone in the other nostril (fentanyl analogs often need 2+ doses). Stay until EMS arrives.',
            ],
            footer: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  ),
                  onPressed: () => ExternalLaunchHelper.dialNumber(context, '911'),
                  icon: const Icon(Icons.call),
                  label: const Text('Call 911 Emergency'),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      ExternalLaunchHelper.dialNumber(context, '18002221222'),
                  icon: const Icon(Icons.local_hospital_outlined),
                  label: const Text('Poison Control 1-800-222-1222'),
                ),
              ],
            ),
          ),
          _sectionCard(
            context,
            icon: Icons.warning_amber_rounded,
            accent: scheme.error,
            title: 'Medical Withdrawal Safety (Alcohol · Benzos · GHB)',
            bullets: const [
              'Stopping heavy daily Alcohol, Benzodiazepines, or GHB abruptly ("cold turkey") can cause life-threatening seizures, hallucinations, or Delirium Tremens (DTs).',
              'Red-flag emergency symptoms: uncontrollable shaking, confusion/disorientation, fever, racing pulse, seeing/hearing things, or seizures -> Call 911 or go to an ER immediately.',
              'Never detox alone from severe GABAergic dependence — medical detox provides safe tapering and stabilization.',
            ],
          ),
          _sectionCard(
            context,
            icon: Icons.timeline_outlined,
            accent: scheme.primary,
            title: 'Post-Acute Withdrawal Syndrome (PAWS): Weeks 2 to 24',
            bullets: const [
              'What it feels like: waves of brain fog, sleep disruption, sudden irritability, flat mood (anhedonia), or out-of-the-blue cravings after physical detox ends.',
              'Why it happens: dopamine, GABA, and stress systems take months to re-regulate — PAWS episodes are temporary brain healing, NOT failure.',
              'Typical wave length: minutes to a few days at a time, spacing farther apart at 30, 90, and 180 days. Protect sleep, food, hydration (HALT), and reach out early.',
            ],
          ),
          _sectionCard(
            context,
            icon: Icons.medication_outlined,
            accent: scheme.tertiary,
            title: 'Medication-Assisted Treatment (MAT / MOUD) & Pathways',
            bullets: const [
              'Evidence-based medications like Buprenorphine, Methadone, and Naltrexone/Vivitrol cut overdose mortality significantly for opioid and alcohol recovery.',
              'Acamprosate and Disulfiram also support alcohol abstinence alongside counseling or peer groups.',
              'You are valid in EVERY pathway inside this app whether you use prescribed recovery medications or abstinence-only approaches.',
            ],
            footer: OutlinedButton.icon(
              onPressed: () =>
                  ExternalLaunchHelper.dialNumber(context, '18006624357'),
              icon: const Icon(Icons.support_agent),
              label: const Text('SAMHSA Treatment Line 1-800-662-4357'),
            ),
          ),
          _sectionCard(
            context,
            icon: Icons.menu_book_outlined,
            accent: scheme.secondary,
            title: 'Recovery & Clinical Terms (Plain Language)',
            bullets: const [
              'HALT: Hungry · Angry · Lonely · Tired — the 4 most common physiological drivers of relapse cravings.',
              'Urge Surfing: Riding the 15-20 minute neurological peak of a craving without fighting or acting on it.',
              'Harm Reduction: Every step that protects life — Naloxone, sterile supplies, safer use plans, Never Use Alone.',
              'IOP / PHP: Intensive Outpatient vs. Partial Hospitalization treatment schedules while living at home.',
            ],
          ),
        ],
      ),
    );
  }
}
