import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/delivery_location.dart';

/// Ajuste del sistema que resuelve un problema de ubicación.
enum LocationFix {
  /// Permiso de la aplicación (bloqueado con "No volver a preguntar").
  appSettings,

  /// Ubicación del dispositivo apagada.
  locationSettings,
}

class LocationException implements Exception {
  const LocationException(this.message, {this.fix});
  final String message;

  /// Ajuste que el usuario puede abrir para resolverlo (null si no hay uno).
  final LocationFix? fix;

  @override
  String toString() => message;
}

/// Ubicación actual del dispositivo.
abstract interface class LocationService {
  Future<DeliveryLocation> current();

  /// Abre los ajustes del sistema que resuelven [fix].
  Future<bool> openSettings(LocationFix fix);
}

/// Usa el GPS (o la ubicación del navegador en web) con permiso del usuario.
/// El permiso se pide solo cuando el cliente toca "Usar mi ubicación"; si lo
/// niega, la dirección se sigue pudiendo escribir a mano.
class DeviceLocationService implements LocationService {
  const DeviceLocationService();

  @override
  Future<DeliveryLocation> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException(
        'Activa la ubicación de tu dispositivo.',
        fix: kIsWeb ? null : LocationFix.locationSettings,
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) {
      throw const LocationException('Sin permiso de ubicación. Puedes escribir la dirección a mano.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        kIsWeb
            ? 'La ubicación está bloqueada. Permítela desde el candado de la barra de direcciones.'
            : 'El permiso de ubicación está bloqueado. Actívalo en Ajustes o escribe la dirección a mano.',
        fix: kIsWeb ? null : LocationFix.appSettings,
      );
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      return DeliveryLocation(latitude: position.latitude, longitude: position.longitude, accuracy: position.accuracy);
    } on TimeoutException {
      throw const LocationException('No pudimos obtener tu ubicación a tiempo. Intenta de nuevo.');
    }
  }

  @override
  Future<bool> openSettings(LocationFix fix) => switch (fix) {
    LocationFix.appSettings => Geolocator.openAppSettings(),
    LocationFix.locationSettings => Geolocator.openLocationSettings(),
  };
}
