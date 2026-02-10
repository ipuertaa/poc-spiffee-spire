# Guía Paso a Paso para Crear Diagramas en Lucidchart

## 🎯 CONFIGURACIÓN INICIAL

### 1. Crear nuevo documento
- Ir a https://lucid.app/
- Click "Create" → "Lucidchart" → "Blank Document"
- Nombrar: "POC mTLS SPIRE + Istio + NLB"

### 2. Agregar librerías de formas
Click en **"+ More Shapes"** y agregar:
- ✅ **AWS Architecture 2021**
- ✅ **Kubernetes** 
- ✅ **Network**
- ✅ **Flowchart**
- ✅ **Entity Relationship**

---

## 🏗️ CREAR DIAGRAMA PRINCIPAL

### PASO 1: Crear contenedores (namespaces)

#### Internet (Azul claro #E6F3FF)
- Forma: **Rectángulo redondeado grande**
- Posición: Top (100, 50)
- Tamaño: 800x150
- Texto: "INTERNET"

#### AWS Cloud (Naranja claro #FFF2E6)  
- Forma: **Nube AWS**
- Posición: Middle-top (100, 220)
- Tamaño: 800x120
- Texto: "AWS CLOUD"

#### EKS Cluster (Verde claro #E6FFE6)
- Forma: **Rectángulo redondeado grande**
- Posición: Bottom (100, 360)
- Tamaño: 800x400
- Texto: "EKS CLUSTER"

### PASO 2: Agregar componentes de Internet

#### Usuario (Azul #0066CC)
- Forma: **Person icon** (de AWS shapes)
- Posición: (150, 80)
- Texto: "👤 Usuario/Browser"

#### DNS Route53 (Azul #0066CC)
- Forma: **Route53 icon** (de AWS shapes)
- Posición: (400, 80)
- Texto: "🌐 DNS Route53\n2048.pocarqnube.com"

### PASO 3: Agregar componentes AWS

#### Network Load Balancer (Naranja #FF6600)
- Forma: **Elastic Load Balancing icon**
- Posición: (400, 250)
- Texto: "⚖️ NLB\nPuerto 80→8080\nPuerto 443→8443"

### PASO 4: Crear namespaces dentro de EKS

#### istio-system namespace (Azul oscuro #003366)
- Forma: **Rectángulo redondeado**
- Posición: (120, 400)
- Tamaño: 200x150
- Texto: "istio-system"

#### game-2048 namespace (Verde #00AA00)
- Forma: **Rectángulo redondeado**
- Posición: (340, 400)
- Tamaño: 200x150
- Texto: "game-2048"

#### test-client namespace (Verde #00AA00)
- Forma: **Rectángulo redondeado**
- Posición: (560, 400)
- Tamaño: 200x150
- Texto: "test-client"

#### spire-server namespace (Morado #9900CC)
- Forma: **Rectángulo redondeado**
- Posición: (120, 570)
- Tamaño: 200x150
- Texto: "spire-server"

### PASO 5: Agregar componentes dentro de namespaces

#### En istio-system:
1. **Istio Gateway** (Azul oscuro #003366)
   - Forma: **Gateway icon**
   - Texto: "🚪 Istio Gateway\nnlb-gateway\n8080: HTTP\n8443: HTTPS+mTLS"

2. **VirtualService** (Azul oscuro #003366)
   - Forma: **Document icon**
   - Texto: "📋 VirtualService\nvs-2048-nlb"

#### En game-2048:
1. **Service 2048** (Verde #00AA00)
   - Forma: **Service icon**
   - Texto: "🎮 Service 2048\n5 pods + sidecars\nPeerAuth: STRICT"

#### En test-client:
1. **Test Client** (Verde #00AA00)
   - Forma: **Pod icon**
   - Texto: "🧪 Test Client\ncurl + istio-proxy\n2/2 containers"

2. **Test No Sidecar** (Rojo #FF0000)
   - Forma: **Pod icon**
   - Texto: "🚫 No Sidecar\ncurl only\n1/1 container"

#### En spire-server:
1. **SPIRE Server** (Morado #9900CC)
   - Forma: **Server icon**
   - Texto: "🔐 SPIRE Server\nTrust Domain:\nexample.org"

2. **SPIRE Agents** (Morado #9900CC)
   - Forma: **DaemonSet icon**
   - Texto: "🤖 SPIRE Agents\nDaemonSet"

---

## 🔗 CREAR CONEXIONES

### FLUJO HTTP EXITOSO (Verde #00AA00)

1. **Usuario → DNS**
   - Flecha verde
   - Texto: "curl http://2048.pocarqnube.com"

2. **DNS → NLB**
   - Flecha verde
   - Texto: "Resuelve a NLB IP"

3. **NLB → Gateway**
   - Flecha verde
   - Texto: "Puerto 80→8080"

4. **Gateway → VirtualService**
   - Flecha verde
   - Texto: "Host match ✅"

5. **VirtualService → Service 2048**
   - Flecha verde
   - Texto: "Enruta a service-2048"

6. **Service 2048 → Usuario**
   - Flecha verde (de vuelta)
   - Texto: "HTTP 200 ✅"

### FLUJO HTTPS FALLIDO (Rojo #FF0000)

1. **Usuario → DNS**
   - Flecha roja
   - Texto: "curl https://2048.pocarqnube.com"

2. **DNS → NLB**
   - Flecha roja
   - Texto: "Resuelve a NLB IP"

3. **NLB → Gateway**
   - Flecha roja
   - Texto: "Puerto 443→8443"

4. **Gateway → X**
   - Flecha roja que termina en X
   - Texto: "ISTIO_MUTUAL\nRequiere certificados mTLS ❌"

### FLUJO mTLS INTERNO (Verde #00AA00)

1. **Test Client → Service 2048**
   - Flecha verde gruesa
   - Texto: "mTLS automático\nSPIFFE certificates ✅"

2. **Test No Sidecar → Service 2048**
   - Flecha roja con X
   - Texto: "Sin mTLS\nConnection refused ❌"

### FLUJO SPIRE (Morado #9900CC)

1. **SPIRE Server → SPIRE Agents**
   - Flecha morada
   - Texto: "Distribuye certificados"

2. **SPIRE Agents → Test Client**
   - Flecha morada
   - Texto: "Certificados SPIRE"

3. **SPIRE Agents → Service 2048**
   - Flecha morada
   - Texto: "Certificados SPIRE"

---

## 🎨 AGREGAR LEYENDA

### Crear caja de leyenda (esquina inferior derecha)
- Forma: **Rectángulo**
- Posición: (650, 600)
- Tamaño: 200x120
- Color: Blanco con borde negro

### Contenido de la leyenda:
```
LEYENDA:
✅ Conexión exitosa (mTLS)
❌ Conexión fallida (sin mTLS)
🔐 Certificados SPIRE
→ HTTP 200
⤫ HTTP 502/Error

TRUST DOMAIN: example.org
PUERTOS: 80→8080, 443→8443
```

---

## 📊 CREAR DIAGRAMAS ADICIONALES

### DIAGRAMA 2: Comparación Con vs Sin Sidecar

#### Lado izquierdo (Verde): CON Sidecar
```
🧪 Test Client Pod
┌─────────────────┐
│  curl           │
│  istio-proxy    │ ← 🔐 Certificados SPIRE
└─────────────────┘
         │ mTLS ✅
         ▼
🎮 Service 2048 Pod
┌─────────────────┐
│  app-2048       │
│  istio-proxy    │ ← 🔐 Certificados SPIRE
└─────────────────┘
         │
         ▼
    ✅ HTTP 200
```

#### Lado derecho (Rojo): SIN Sidecar
```
🚫 Test No Sidecar Pod
┌─────────────────┐
│  curl           │ ← ❌ Sin certificados
└─────────────────┘
         │ HTTP normal
         ▼
🎮 Service 2048 Pod
┌─────────────────┐
│  app-2048       │
│  istio-proxy    │ ← Rechaza conexión
└─────────────────┘
         │
         ▼
    ❌ Connection Refused
```

### DIAGRAMA 3: Flujo de Certificados SPIRE

```
🔐 SPIRE Server
    │ Trust Domain: example.org
    ▼
🤖 SPIRE Agent (DaemonSet)
    │ Distribuye certificados
    ▼
📜 Certificados en Sidecar:
    • svid.pem (identidad)
    • key.pem (clave privada)
    • bundle.pem (CA bundle)
    
🆔 SPIFFE ID:
    spiffe://example.org/ns/test-client/sa/test-client-sa
    │
    │ TLS Handshake
    ▼
🆔 SPIFFE ID:
    spiffe://example.org/ns/game-2048/sa/default
    │
    ▼
✅ mTLS Establecido
```

---

## 💡 TIPS PARA LUCIDCHART

### Atajos útiles:
- **Ctrl+D**: Duplicar elemento
- **Ctrl+G**: Agrupar elementos
- **Shift+Click**: Seleccionar múltiples elementos
- **Alt+Drag**: Copiar mientras arrastras

### Mejores prácticas:
1. **Usar grids**: View → Show Grid
2. **Alinear elementos**: Usar guías automáticas
3. **Colores consistentes**: Crear paleta personalizada
4. **Texto legible**: Mínimo 10pt, fuente Arial/Helvetica
5. **Exportar en alta calidad**: File → Download → PNG (300 DPI)

### Formas recomendadas por tipo:
- **Pods**: Rectángulos redondeados pequeños
- **Services**: Círculos o hexágonos
- **Namespaces**: Rectángulos grandes con bordes punteados
- **AWS Services**: Iconos oficiales de AWS
- **Conexiones exitosas**: Flechas verdes gruesas
- **Conexiones fallidas**: Flechas rojas con línea punteada