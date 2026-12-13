# Reglas de R8 para el build de release (Flutter agrega este archivo automáticamente).

# ML Kit (escáner de códigos de barras, mobile_scanner) descubre sus componentes por reflexión:
# ComponentDiscovery instancia cada *Registrar con su constructor vacío. Sin esta regla R8 lo
# elimina y en release el escáner falla ("Could not instantiate ...ComponentRegistrar" y
# NullPointerException en mobile_scanner). Detectado en las pruebas en teléfono (F8.3).
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
-keep class com.google.mlkit.**.*Registrar { <init>(); }
