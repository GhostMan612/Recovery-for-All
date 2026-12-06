// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../core/resources/external_launch_helper.dart';

class NativeResource {
  final String name;
  final String address;
  final String city;
  final String phone;
  final double latitude;
  final double longitude;
  final String type;
  final String description;
  final List<String> programs;
  final String? websiteUrl;
  const NativeResource({
    required this.name,
    required this.address,
    required this.city,
    required this.phone,
    required this.latitude,
    required this.longitude,
    required this.type,
    required this.description,
    required this.programs,
    this.websiteUrl,
  });
}
class NativeResourcesGrid extends StatefulWidget {
  final Position? userPosition;
  final VoidCallback? onResourceTap;
  const NativeResourcesGrid({
    super.key,
    this.userPosition,
    this.onResourceTap,
  });
  @override
  State<NativeResourcesGrid> createState() => _NativeResourcesGridState();
}
class _NativeResourcesGridState extends State<NativeResourcesGrid> {
  final List<NativeResource> _resources = const [
    NativeResource(
      name: 'Khunsi Onikan Outpatient Program',
      address: '579 Wells Street',
      city: 'St. Paul, MN',
      phone: '651-300-4585',
      latitude: 44.9612,
      longitude: -93.0772,
      type: 'Outpatient',
      description: 'Culturally specific healing center focusing on holistic community-based recovery.',
      programs: ['Wellbriety', 'Outpatient SUD', 'Counseling'],
    ),
    NativeResource(
      name: 'Indigenous Peoples Task Force',
      address: '1335 E 23rd Street',
      city: 'Minneapolis, MN',
      phone: '612-870-1723',
      latitude: 44.9592,
      longitude: -93.2554,
      type: 'Harm Reduction & Cultural Healing',
      description: 'Culturally grounded harm reduction, peer outreach, naloxone access, and Indigenous community healing.',
      programs: ['Harm Reduction', 'Peer Support', 'Cultural Healing'],
      websiteUrl: 'https://indigenouspeoplestf.org/',
    ),
    NativeResource(
      name: 'Native American Community Clinic (NACC)',
      address: '1213 E Franklin Ave',
      city: 'Minneapolis, MN',
      phone: '612-872-8086',
      latitude: 44.9628,
      longitude: -93.2564,
      type: 'Clinic & MAT / SUD Care',
      description: 'Integrated medical, behavioral health, and culturally grounded substance-use & MAT care.',
      programs: ['MAT Care', 'Behavioral Health', 'Primary Care'],
      websiteUrl: 'https://nacc-healthcare.org/',
    ),
  ];
  double _calculateDistance(double lat, double lon) {
    if (widget.userPosition == null) return -1.0;
    return Geolocator.distanceBetween(
          widget.userPosition!.latitude,
          widget.userPosition!.longitude,
          lat,
          lon,
        ) * 0.000621371;
  }
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(16.0),
      itemCount: _resources.length,
      itemBuilder: (context, index) {
        final resource = _resources[index];
        final distance = _calculateDistance(resource.latitude, resource.longitude);
        return InkWell(
          onTap: widget.onResourceTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            margin: const EdgeInsets.only(bottom: 16.0),
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16.0),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  resource.name,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  resource.description,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  children: resource.programs.map((program) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        program,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                          fontSize: 12,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Divider(color: Theme.of(context).colorScheme.outlineVariant, height: 1),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined, color: Theme.of(context).colorScheme.outline, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          resource.city,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    if (distance >= 0)
                      Text(
                        '${distance.toStringAsFixed(1)} mi away',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          widget.onResourceTap?.call();
                          ExternalLaunchHelper.dialNumber(
                            context,
                            resource.phone,
                            label: resource.name,
                          );
                        },
                        icon: const Icon(Icons.phone_outlined, size: 16),
                        label: Text(resource.phone),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          widget.onResourceTap?.call();
                          final query = '${resource.address}, ${resource.city}';
                          ExternalLaunchHelper.openUri(
                            context,
                            Uri.parse(
                              'geo:${resource.latitude},${resource.longitude}?q=${Uri.encodeComponent(query)}',
                            ),
                            label: '${resource.name} directions',
                            fallbackMapsQuery: query,
                          );
                        },
                        icon: const Icon(Icons.directions_outlined, size: 16),
                        label: const Text('Directions'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
