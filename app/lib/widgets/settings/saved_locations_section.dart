import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/saved_location.dart';
import '../../state/settings_store.dart';
import '../../util/location_geofences.dart';
import '../../util/snack.dart';
import '../form_dialog.dart';
import 'location_map_picker.dart';
import '../../theme.dart';
import '../../l10n/l10n.dart';

class SavedLocationsSection extends StatelessWidget {
  const SavedLocationsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            context.l10n.placesHint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final location in settings.savedLocations)
          ListTile(
            key: ValueKey('saved-location-${location.id}'),
            leading: const Icon(Icons.place_outlined),
            title: Text(location.name),
            subtitle: Text(
              '${location.latitude.toStringAsFixed(5)}, '
              '${location.longitude.toStringAsFixed(5)} · '
              '${context.l10n.placeRadius(location.radiusMeters.round())}',
            ),
            onTap: () => SavedLocationDialog.show(context, location),
            trailing: IconButton(
              tooltip: context.l10n.deleteThing(location.name),
              icon: const Icon(Icons.delete_outline),
              onPressed: () => settings.removeSavedLocation(location.id),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('add-saved-location'),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: Text(context.l10n.placeAdd),
              onPressed: () => SavedLocationDialog.show(context, null),
            ),
          ),
        ),
        if (!LocationGeofences.supported)
          Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(context.l10n.placesMobileOnly),
          ),
      ],
    );
  }
}

class SavedLocationDialog extends StatefulWidget {
  final SavedLocation? location;

  const SavedLocationDialog({super.key, this.location});

  static Future<void> show(BuildContext context, SavedLocation? location) =>
      showFormDialog<void>(
        context,
        builder: (_) => SavedLocationDialog(location: location),
      );

  @override
  State<SavedLocationDialog> createState() => _SavedLocationDialogState();
}

class _SavedLocationDialogState extends State<SavedLocationDialog> {
  /// Where a place with no coordinates yet starts: the middle of the map,
  /// zoomed out far enough that panning to your own part of the world is a
  /// couple of gestures. "Use current location" is the short way there.
  static const double _fallbackLatitude = 46.948;
  static const double _fallbackLongitude = 7.4474;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _latitude;
  late final TextEditingController _longitude;
  late final TextEditingController _radius;

  // What the map is showing. Deliberately the last values that *parsed*, not
  // whatever the fields currently hold: halfway through typing "46.9" the
  // latitude reads 46, and a map that jumps to the equator and back on every
  // keystroke is unusable.
  late double _mapLatitude;
  late double _mapLongitude;
  late double _mapRadius;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    final location = widget.location;
    _name = TextEditingController(text: location?.name ?? '');
    // A new place starts on the coordinates the map opens at, rather than
    // empty: the pin is then always the thing that gets saved, and moving it
    // is the whole edit. Nothing is saved until the dialog is submitted.
    _latitude = TextEditingController(
      text: (location?.latitude ?? _fallbackLatitude).toStringAsFixed(6),
    );
    _longitude = TextEditingController(
      text: (location?.longitude ?? _fallbackLongitude).toStringAsFixed(6),
    );
    _radius = TextEditingController(
      text: (location?.radiusMeters ?? 150).round().toString(),
    );
    _mapLatitude = location?.latitude ?? _fallbackLatitude;
    _mapLongitude = location?.longitude ?? _fallbackLongitude;
    _mapRadius = location?.radiusMeters ?? 150;
    _latitude.addListener(_onCoordinateTyped);
    _longitude.addListener(_onCoordinateTyped);
    _radius.addListener(_onCoordinateTyped);
  }

  @override
  void dispose() {
    _name.dispose();
    _latitude.dispose();
    _longitude.dispose();
    _radius.dispose();
    super.dispose();
  }

  /// The map follows the fields as they are typed, not only on save.
  void _onCoordinateTyped() {
    final latitude = _parsed(_latitude, -90, 90);
    final longitude = _parsed(_longitude, -180, 180);
    final radius = _parsed(_radius, 50, 5000);
    if (latitude == _mapLatitude &&
        longitude == _mapLongitude &&
        radius == _mapRadius) {
      return;
    }
    setState(() {
      _mapLatitude = latitude ?? _mapLatitude;
      _mapLongitude = longitude ?? _mapLongitude;
      _mapRadius = radius ?? _mapRadius;
    });
  }

  double? _parsed(TextEditingController controller, double min, double max) {
    final value = double.tryParse(controller.text.trim());
    if (value == null || value < min || value > max) return null;
    return value;
  }

  /// Panning the map is the same edit as typing coordinates, so it writes to
  /// the same fields rather than keeping a second copy of the truth.
  void _onMapMoved(({double latitude, double longitude}) point) {
    _latitude.text = point.latitude.toStringAsFixed(6);
    _longitude.text = point.longitude.toStringAsFixed(6);
  }

  String? _coordinateValidator(String? raw, double min, double max) {
    final value = double.tryParse(raw?.trim() ?? '');
    if (value == null || value < min || value > max) {
      return context.l10n.enterValueBetween(min, max);
    }
    return null;
  }

  Future<void> _useCurrentPosition() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final position = await LocationGeofences.instance.currentPosition();
      if (!mounted) return;
      if (position == null) {
        showAppSnack(
          context.l10n.locationUnavailable,
          icon: Icons.location_disabled_outlined,
          kind: SnackKind.warning,
        );
        return;
      }
      _latitude.text = position.latitude.toStringAsFixed(6);
      _longitude.text = position.longitude.toStringAsFixed(6);
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context.l10n.locationUnknown,
          icon: Icons.location_disabled_outlined,
          kind: SnackKind.warning,
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final settings = context.read<SettingsStore>();
    final args = (
      name: _name.text.trim(),
      latitude: double.parse(_latitude.text.trim()),
      longitude: double.parse(_longitude.text.trim()),
      radius: double.parse(_radius.text.trim()),
    );
    final existing = widget.location;
    if (existing == null) {
      settings.addSavedLocation(
        name: args.name,
        latitude: args.latitude,
        longitude: args.longitude,
        radiusMeters: args.radius,
      );
    } else {
      settings.updateSavedLocation(
        existing.id,
        name: args.name,
        latitude: args.latitude,
        longitude: args.longitude,
        radiusMeters: args.radius,
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: Text(
      widget.location == null ? context.l10n.placeAdd : context.l10n.placeEdit,
    ),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _name,
            autofocus: widget.location == null,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: context.l10n.paletteName,
              hintText: context.l10n.placeNameExample,
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? context.l10n.enterName
                : null,
          ),
          const SizedBox(height: kSpaceMd),
          LocationMapPicker(
            latitude: _mapLatitude,
            longitude: _mapLongitude,
            radiusMeters: _mapRadius,
            onMoved: _onMapMoved,
          ),
          const SizedBox(height: kSpaceInline),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.placeDragHint,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (LocationGeofences.supported) ...[
                const SizedBox(width: kSpaceSm),
                IconButton.filledTonal(
                  key: const ValueKey('use-current-location'),
                  tooltip: context.l10n.placeUseCurrent,
                  onPressed: _locating ? null : _useCurrentPosition,
                  icon: _locating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location),
                ),
              ],
            ],
          ),
          const SizedBox(height: kSpaceMd),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _latitude,
                  decoration: InputDecoration(labelText: context.l10n.latitude),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  validator: (value) => _coordinateValidator(value, -90, 90),
                ),
              ),
              const SizedBox(width: kSpaceMd),
              Expanded(
                child: TextFormField(
                  controller: _longitude,
                  decoration: InputDecoration(
                    labelText: context.l10n.longitude,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  validator: (value) => _coordinateValidator(value, -180, 180),
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpaceMd),
          TextFormField(
            controller: _radius,
            decoration: InputDecoration(
              labelText: context.l10n.placeRadiusLabel,
              helperText: context.l10n.placeRadiusHint,
            ),
            keyboardType: TextInputType.number,
            validator: (raw) {
              final value = double.tryParse(raw?.trim() ?? '');
              if (value == null || value < 50 || value > 5000) {
                return context.l10n.placeRadiusInvalid;
              }
              return null;
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(onPressed: _save, child: Text(context.l10n.save)),
    ],
  );
}
