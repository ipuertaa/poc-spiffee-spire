# Diagramas de Arquitectura - POC mTLS con SPIRE + Istio + NLB

## 📋 ESCENARIOS A DIAGRAMAR

1. **Arquitectura General del POC**
2. **Flujo de Tráfico HTTP (Funciona)**
3. **Flujo de Tráfico HTTPS (Falla desde exterior)**
4. **Flujo mTLS Interno (Funciona)**
5. **Comparación: Con Sidecar vs Sin Sidecar**
6. **Negociación de Certificados SPIRE**

---

## 🎯 DIAGRAMA 1: ARQUITECTURA GENERAL DEL POC

### Componentes para Lucidchart:

```
┌─────────────────────────────────────────────────────────────────┐
│                        INTERNET                                 │
│                                                                 │
│  👤 Usuario/Browser                                             │
│      │                                                         │
│      │ HTTP: ✅ 200                                            │
│      │ HTTPS: ❌ 502 (requiere mTLS)                          │
│      ▼                                                         │
│                                                                 │
│  🌐 DNS: 2048.pocarqnube.com                                   │
│      │ (Route53)                                               │
│      ▼                                                         │
└─────────────────────────────────────────────────────────────────┘
                               │
                               ▼
┌─────────────────────────────────────────────────────────────────┐
│                      AWS CLOUD                                 │
│                                                                 │
│  ⚖️ Network Load Balancer (NLB)                                │
│     • Puerto 80 → 8080 (HTTP)                                  │
│     • Puerto 443 → 8443 (HTTPS)                                │
│     • Tipo: internet-facing                                    │
│                               │                                 │
│                               ▼                                 │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │                EKS CLUSTER                              │   │
│  │                                                         │   │
│  │  ┌─────────────────────────────────────────────────┐   │   │
│  │  │            istio-system namespace               │   │   │
│  │  │                                                 │   │   │
│  │  │  🚪 Istio Gateway (nlb-gateway)                │   │   │
│  │  │     • Puerto 8080: HTTP                        │   │   │
│  │  │     • Puerto 8443: HTTPS + ISTIO_MUTUAL        │   │   │
│  │  │     • Host: 2048.pocarqnube.com                │   │   │
│  │  │                     │                           │   │   │
│  │  │                     ▼                           │   │   │
│  │  │  📋 VirtualService (vs-2048-nlb)               │   │   │
│  │  │     • Enruta a: service-2048.game-2048         │   │   │
│  │  │                                                 │   │   │
│  │  └─────────────────────────────────────────────────┘   │   │
│  │                               │                         │   │
│  │                               ▼                         │   │
│  │  ┌─────────────────────────────────────────────────┐   │   │
│  │  │            game-2048 namespace                  │   │   │
│  │  │                                                 │   │   │
│  │  │  🎮 Service 2048 (5 pods)                      │   │   │
│  │  │     • app-2048 + istio-proxy (sidecar)         │   │   │
│  │  │     • PeerAuthentication: STRICT               │   │   │
│  │  │     • Requiere mTLS para todas las conexiones  │   │   │
│  │  │                                                 │   │   │
│  │  └─────────────────────────────────────────────────┘   │   │
│  │                                                         │   │
│  │  ┌─────────────────────────────────────────────────┐   │   │
│  │  │            test-client namespace                │   │   │
│  │  │                                                 │   │   │
│  │  │  🧪 Test Client                                 │   │   │
│  │  │     • curl + istio-proxy (sidecar)             │   │   │
│  │  │     • SPIFFE ID: spiffe://example.org/...      │   │   │
│  │  │     • Puede hacer mTLS ✅                       │   │   │
│  │  │                                                 │   │   │
│  │  └─────────────────────────────────────────────────┘   │   │
│  │                                                         │   │
│  │  ┌─────────────────────────────────────────────────┐   │   │
│  │  │            spire-server namespace               │   │   │
│  │  │                                                 │   │   │
│  │  │  🔐 SPIRE Server                                │   │   │
│  │  │     • Trust Domain: example.org                │   │   │
│  │  │     • Genera certificados X.509                │   │   │
│  │  │     • Valida identidades SPIFFE                │   │   │
│  │  │                                                 │   │   │
│  │  │  🤖 SPIRE Agents (DaemonSet)                   │   │   │
│  │  │     • En cada nodo                             │   │   │
│  │  │     • Distribuye certificados                  │   │   │
│  │  │                                                 │   │   │
│  │  └─────────────────────────────────────────────────┘   │   │
│  │                                                         │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### Colores sugeridos para Lucidchart:
- **Internet/Usuario**: Azul claro
- **AWS NLB**: Naranja
- **EKS Cluster**: Verde claro
- **Istio Components**: Azul oscuro
- **SPIRE Components**: Rojo/Rosa
- **Aplicaciones**: Verde oscuro
- **Conexiones exitosas**: Verde
- **Conexiones fallidas**: Rojo

---

## 🎯 DIAGRAMA 2: FLUJO HTTP (FUNCIONA)

```
👤 Usuario
    │
    │ curl http://2048.pocarqnube.com
    ▼
🌐 DNS Route53
    │ resuelve a NLB IP
    ▼
⚖️ NLB
    │ Puerto 80 → 8080
    ▼
🚪 Istio Gateway
    │ Acepta HTTP en puerto 8080
    │ Host: 2048.pocarqnube.com ✅
    ▼
📋 VirtualService
    │ Enruta a service-2048.game-2048
    ▼
🎮 Service 2048
    │ mTLS automático (sidecar to sidecar)
    ▼
✅ HTTP 200 Response
```

### Anotaciones:
- **Verde**: Flujo exitoso
- **Texto**: "mTLS automático entre sidecars"
- **Resultado**: "✅ HTTP 200 - Funciona"

---

## 🎯 DIAGRAMA 3: FLUJO HTTPS (FALLA DESDE EXTERIOR)

```
👤 Usuario
    │
    │ curl https://2048.pocarqnube.com
    ▼
🌐 DNS Route53
    │ resuelve a NLB IP
    ▼
⚖️ NLB
    │ Puerto 443 → 8443
    ▼
🚪 Istio Gateway
    │ Puerto 8443: ISTIO_MUTUAL
    │ Requiere certificados mTLS ❌
    │ Usuario NO tiene certificados SPIRE
    ▼
❌ HTTP 502/Error
```

### Anotaciones:
- **Rojo**: Flujo fallido
- **Texto**: "Requiere certificados SPIRE"
- **Resultado**: "❌ HTTP 502 - Falla (como esperado)"

---

## 🎯 DIAGRAMA 4: FLUJO mTLS INTERNO (FUNCIONA)

```
🧪 Test Client (con sidecar)
    │ Certificados SPIRE ✅
    │ SPIFFE ID: spiffe://example.org/ns/test-client/sa/test-client-sa
    ▼
🔐 Istio Proxy (sidecar)
    │ Negocia mTLS automáticamente
    │ Usa certificados de SPIRE Server
    ▼
🌐 Service Mesh (dentro del cluster)
    │ mTLS end-to-end
    ▼
🔐 Istio Proxy (sidecar del servicio)
    │ Valida certificados
    │ SPIFFE ID: spiffe://example.org/ns/game-2048/sa/default
    ▼
🎮 Service 2048
    │ PeerAuthentication: STRICT ✅
    ▼
✅ HTTP 200 Response
```

### Anotaciones:
- **Verde**: Flujo exitoso con mTLS
- **Certificados**: Mostrar iconos de certificados
- **Trust Domain**: "example.org"

---

## 🎯 DIAGRAMA 5: COMPARACIÓN CON vs SIN SIDECAR

### Lado A: CON Sidecar ✅
```
🧪 Pod con Sidecar
┌─────────────────┐
│  curl container │
│  istio-proxy    │ ← Certificados SPIRE
└─────────────────┘
         │
         │ mTLS automático
         ▼
🎮 Service 2048
┌─────────────────┐
│  app-2048       │
│  istio-proxy    │ ← Certificados SPIRE
└─────────────────┘
         │
         ▼
    ✅ HTTP 200
```

### Lado B: SIN Sidecar ❌
```
🚫 Pod sin Sidecar
┌─────────────────┐
│  curl container │ ← Sin certificados
└─────────────────┘
         │
         │ HTTP normal (sin mTLS)
         ▼
🎮 Service 2048
┌─────────────────┐
│  app-2048       │
│  istio-proxy    │ ← Rechaza conexión
└─────────────────┘
         │
         ▼
    ❌ Connection Refused
```

---

## 🎯 DIAGRAMA 6: NEGOCIACIÓN DE CERTIFICADOS SPIRE

```
🔐 SPIRE Server
    │ Trust Domain: example.org
    │ Genera certificados X.509
    ▼
🤖 SPIRE Agent (DaemonSet)
    │ Distribuye certificados
    ▼
┌─────────────────────────────────────┐
│           Istio Sidecar             │
│                                     │
│  📜 Certificados SPIRE:             │
│  • svid.pem (identidad)            │
│  • key.pem (clave privada)         │
│  • bundle.pem (CA bundle)          │
│                                     │
│  🆔 SPIFFE ID:                      │
│  spiffe://example.org/ns/.../sa/... │
└─────────────────────────────────────┘
    │
    │ TLS Handshake
    ▼
┌─────────────────────────────────────┐
│        Otro Istio Sidecar           │
│                                     │
│  1. Presenta certificado           │
│  2. Valida SPIFFE ID                │
│  3. Verifica trust domain          │
│  4. Establece mTLS                  │
└─────────────────────────────────────┘
    │
    ▼
✅ Conexión mTLS Establecida
```

---

## 📋 INSTRUCCIONES PARA LUCIDCHART

### 1. Crear nuevo diagrama
- Selecciona "Blank Document"
- Usa "AWS Architecture" shapes
- Agrega "Kubernetes" shapes si están disponibles

### 2. Elementos a usar:
- **Rectángulos**: Para namespaces y pods
- **Cilindros**: Para servicios y bases de datos
- **Nubes**: Para AWS y internet
- **Flechas**: Para flujos de datos
- **Iconos**: AWS NLB, Kubernetes, certificados

### 3. Colores recomendados:
- **Verde**: Flujos exitosos, componentes funcionando
- **Rojo**: Flujos fallidos, errores
- **Azul**: Componentes de red e infraestructura
- **Naranja**: AWS services
- **Morado**: SPIRE/seguridad

### 4. Texto a incluir:
- **Trust Domain**: example.org
- **SPIFFE IDs**: spiffe://example.org/ns/.../sa/...
- **Puertos**: 80→8080, 443→8443
- **Resultados**: HTTP 200, HTTP 502, etc.

### 5. Leyenda:
```
✅ Conexión exitosa (mTLS)
❌ Conexión fallida (sin mTLS)
🔐 Certificados SPIRE
🚪 Istio Gateway
📋 VirtualService
🎮 Aplicación
```

¿Te gustaría que cree algún diagrama específico en formato más detallado o que ajuste alguno de estos escenarios?