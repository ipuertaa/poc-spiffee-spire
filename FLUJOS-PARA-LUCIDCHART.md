# Flujos de Datos para Diagramar en Lucidchart

## 🎯 FLUJO 1: HTTP EXITOSO (Verde)

```
Secuencia: Usuario → DNS → NLB → Gateway → VirtualService → Service 2048 → Response

Paso 1: Usuario
- Acción: curl http://2048.pocarqnube.com
- Color: Azul
- Resultado: Inicia request

Paso 2: DNS Route53
- Acción: Resuelve 2048.pocarqnube.com
- Color: Azul
- Resultado: Retorna IP del NLB

Paso 3: NLB
- Acción: Recibe puerto 80 → reenvía a 8080
- Color: Naranja
- Resultado: Forwarding exitoso

Paso 4: Istio Gateway
- Acción: Acepta HTTP en puerto 8080
- Color: Verde
- Resultado: Host match ✅

Paso 5: VirtualService
- Acción: Enruta a service-2048.game-2048
- Color: Verde
- Resultado: Routing exitoso

Paso 6: Service 2048
- Acción: mTLS automático entre sidecars
- Color: Verde
- Resultado: HTTP 200 ✅
```

## 🎯 FLUJO 2: HTTPS FALLIDO (Rojo)

```
Secuencia: Usuario → DNS → NLB → Gateway → ERROR

Paso 1: Usuario
- Acción: curl https://2048.pocarqnube.com
- Color: Azul
- Resultado: Inicia request HTTPS

Paso 2: DNS Route53
- Acción: Resuelve 2048.pocarqnube.com
- Color: Azul
- Resultado: Retorna IP del NLB

Paso 3: NLB
- Acción: Recibe puerto 443 → reenvía a 8443
- Color: Naranja
- Resultado: Forwarding exitoso

Paso 4: Istio Gateway
- Acción: Puerto 8443 requiere ISTIO_MUTUAL
- Color: Rojo
- Resultado: Usuario NO tiene certificados mTLS ❌

Paso 5: ERROR
- Acción: Gateway rechaza conexión
- Color: Rojo
- Resultado: HTTP 502 ❌
```

## 🎯 FLUJO 3: mTLS INTERNO EXITOSO (Verde)

```
Secuencia: Test Client → Sidecar → Service Mesh → Sidecar → Service 2048

Paso 1: Test Client
- Acción: curl http://service-2048.game-2048.svc.cluster.local
- Color: Verde
- Certificados: ✅ SPIRE certificates

Paso 2: Istio Proxy (Cliente)
- Acción: Negocia mTLS automáticamente
- Color: Verde
- SPIFFE ID: spiffe://example.org/ns/test-client/sa/test-client-sa

Paso 3: Service Mesh
- Acción: mTLS end-to-end
- Color: Verde
- Trust Domain: example.org

Paso 4: Istio Proxy (Servicio)
- Acción: Valida certificados del cliente
- Color: Verde
- SPIFFE ID: spiffe://example.org/ns/game-2048/sa/default

Paso 5: Service 2048
- Acción: PeerAuthentication STRICT ✅
- Color: Verde
- Resultado: HTTP 200 ✅
```

## 🎯 FLUJO 4: SIN SIDECAR FALLIDO (Rojo)

```
Secuencia: Pod Sin Sidecar → Service 2048 → ERROR

Paso 1: Pod Sin Sidecar
- Acción: curl http://service-2048.game-2048.svc.cluster.local
- Color: Rojo
- Certificados: ❌ NO tiene certificados SPIRE

Paso 2: Conexión Directa
- Acción: Intenta HTTP normal (sin mTLS)
- Color: Rojo
- Problema: No puede establecer mTLS

Paso 3: Istio Proxy (Servicio)
- Acción: PeerAuthentication STRICT rechaza
- Color: Rojo
- Razón: Requiere mTLS válido

Paso 4: ERROR
- Acción: Conexión rechazada
- Color: Rojo
- Resultado: Connection Refused ❌
```

---

## 📊 ELEMENTOS VISUALES PARA LUCIDCHART

### Iconos Recomendados:
- 👤 **Usuario**: Person icon
- 🌐 **DNS**: Cloud/Globe icon
- ⚖️ **NLB**: AWS Load Balancer icon
- 🚪 **Gateway**: Door/Gateway icon
- 📋 **VirtualService**: Document/Config icon
- 🎮 **Service 2048**: Application/Game icon
- 🧪 **Test Client**: Test tube/Lab icon
- 🔐 **SPIRE**: Lock/Certificate icon
- 🤖 **Agent**: Robot/Agent icon

### Colores por Estado:
- **Verde (#00FF00)**: Conexiones exitosas, componentes funcionando
- **Rojo (#FF0000)**: Conexiones fallidas, errores
- **Azul (#0066CC)**: Componentes de red, DNS
- **Naranja (#FF6600)**: AWS services
- **Morado (#9900CC)**: SPIRE/Seguridad
- **Gris (#666666)**: Componentes inactivos

### Formas Recomendadas:
- **Rectángulos**: Pods, Services
- **Rectángulos redondeados**: Namespaces
- **Cilindros**: Bases de datos, almacenamiento
- **Nubes**: Internet, AWS
- **Diamantes**: Decisiones, validaciones
- **Círculos**: Procesos, acciones

### Texto en Conexiones:
- **HTTP 200** (verde)
- **HTTP 502** (rojo)
- **mTLS ✅** (verde)
- **No mTLS ❌** (rojo)
- **Port 80→8080** (azul)
- **Port 443→8443** (azul)

---

## 🎨 PLANTILLA DE LEYENDA

```
LEYENDA:
✅ Conexión exitosa con mTLS
❌ Conexión fallida sin mTLS
🔐 Certificados SPIRE presentes
🚫 Sin certificados SPIRE
→ Flujo de datos exitoso
⤫ Flujo de datos fallido

TRUST DOMAIN: example.org

PUERTOS:
• 80 → 8080 (HTTP)
• 443 → 8443 (HTTPS + mTLS)

NAMESPACES:
• istio-system: Gateway, VirtualService
• game-2048: Servicio 2048 + PeerAuth STRICT
• test-client: Cliente con sidecar
• spire-server: SPIRE Server + Agents
• default: Cliente sin sidecar (falla)
```

---

## 📋 PASOS PARA IMPORTAR EN LUCIDCHART

1. **Crear nuevo diagrama**
   - Selecciona "AWS Architecture" template
   - Agrega "Kubernetes" shapes library

2. **Importar datos**
   - File → Import Data → CSV
   - Usa el archivo `lucidchart-import.csv`

3. **Aplicar estilos**
   - Verde: Componentes funcionando
   - Rojo: Componentes con error
   - Azul: Infraestructura de red

4. **Agregar flujos**
   - Usa flechas para conectar componentes
   - Etiqueta cada conexión con el resultado
   - Agrupa por namespace con rectángulos

5. **Finalizar**
   - Agrega la leyenda
   - Incluye título y descripción
   - Exporta como PNG/PDF

¿Te gustaría que cree algún diagrama específico en otro formato o que detalle más algún flujo en particular?