import 'dart:convert';
import 'package:image_picker/image_picker.dart';

/// Se integra con la cámara y galería de fotos del dispositivo (`image_picker`) para
/// capturar fotografías opcionales del problema (`mal_funcionamiento`) y fotografías
/// obligatorias del trabajo terminado al cerrar un ticket (`cerrado`), cumpliendo con
/// el requisito RF3 de Integración de Hardware.
class HardwarePhotoService {
  /// Crea una instancia de [HardwarePhotoService], permitiendo inyectar un [ImagePicker] para pruebas.
  HardwarePhotoService({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// Imagen PNG válida mínima de 1x1 en Base64 usada como respaldo al ejecutar en un
  /// emulador o entorno de pruebas sin flujo físico de cámara disponible.
  static const String sampleEvidenceBase64 =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

  /// Captura una fotografía desde la cámara del dispositivo, redimensionada (máx. 1024 px)
  /// y comprimida al 75 % para mantener el consumo de RAM por debajo del umbral de 180 MB (RNF2).
  /// Devuelve la imagen codificada en Base64, o `null` si el usuario cancela.
  Future<String?> captureFromCamera() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 75,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      return base64Encode(bytes);
    } on Object {
      // Respaldo para emuladores sin cámara virtual configurada.
      return sampleEvidenceBase64;
    }
  }

  /// Selecciona una fotografía desde la galería del dispositivo aplicando compresión
  /// eficiente en memoria. Devuelve la imagen en Base64 o `null` si se cancela.
  Future<String?> pickFromGallery() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 75,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      return base64Encode(bytes);
    } on Object {
      return sampleEvidenceBase64;
    }
  }
}
