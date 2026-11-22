// test/resource_viewer/resource_policy_and_launch_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/core/resources/aa_step_resources.dart';
import 'package:recovery_for_all/core/resources/external_launch_helper.dart';
import 'package:recovery_for_all/core/resources/resource_policy.dart';
import 'package:recovery_for_all/core/resources/resource_request.dart';
import 'package:recovery_for_all/services/resource_link_health.dart';

void main() {
  group('ResourcePolicy cross-origin redirect and JS allowlist', () {
    test('classifies cross-origin navigation relative to currentUri', () {
      final request = ResourceRequest(
        uri: Uri.parse('https://smartrecovery.org/'),
        title: 'SMART Recovery',
        sourceId: 'smart_main',
      );
      final decision = ResourcePolicy.defaultPolicy.classify(
        request,
        currentUri: Uri.parse('https://www.aa.org/the-big-book'),
      );
      expect(decision.route, ResourceRoute.requiresExternalApproval);
    });

    test('keeps JS disabled on static sites and enables interactive directories', () {
      expect(
        ResourcePolicy.defaultPolicy
            .requiresInteractiveJs(Uri.parse('https://www.aa.org/')),
        isFalse,
      );
      expect(
        ResourcePolicy.defaultPolicy
            .requiresInteractiveJs(Uri.parse('https://findtreatment.gov/')),
        isTrue,
      );
    });
  });

  group('ExternalLaunchHelper validation & URL registry coverage', () {
    test('validates safe launch schemes and blocks javascript/localhost URLs', () {
      expect(
        ExternalLaunchHelper.validationError(Uri.parse('https://aa.org')),
        isNull,
      );
      expect(
        ExternalLaunchHelper.validationError(Uri.parse('tel:988')),
        isNull,
      );
      expect(
        ExternalLaunchHelper.validationError(Uri.parse('sms:741741')),
        isNull,
      );
      expect(
        ExternalLaunchHelper.validationError(Uri.parse('javascript:alert(1)')),
        isNotNull,
      );
      expect(
        ExternalLaunchHelper.validationError(Uri.parse('https://localhost/')),
        isNotNull,
      );
    });

    test('ResourceLinkHealth registry includes AaStepResources URLs', () {
      final urls = ResourceLinkHealth.allRegistryUrls();
      for (final stepRes in AaStepResources.all) {
        expect(urls, contains(stepRes.uri.toString()));
      }
    });
  });
}
