# Esquema de Responsabilidades: Istio + SPIRE Integration

## 🏗️ Arquitectura de Componentes

```
┌─────────────────────────────────────────────────────────────────┐
│                        KUBERNETES CLUSTER                        │
│                                                                  │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │                      SPIRE SERVER                          │ │
│  │  • Emisión de SVIDs (X.509 y JWT)                         │ │
│  │  • Gestión del Trust Domain                               │ │
│  │  • Registro de workloads                                  │ │
│  │  • Atestación de nodos                                    │ │
│  │  • Gestión de federación (trust bundles)                 │ │
│  └────────────────────────────────────────────────────────────┘ │
│                              ↕                                   │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │              SPIRE CONTROLLER MANAGER                      │ │
│  │  • Auto-registro de workloads (ClusterSPIFFEID)          │ │
│  │  • Sincronización con Kubernetes API                     │ │
│  │  • Gestión de CRDs (Custom Resource Definitions)         │ │
│  └────────────────────────────────────────────────────────────┘ │
│                              ↕                                   │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │                    SPIRE AGENT (DaemonSet)                 │ │
│  │  • Atestación de workloads locales                        │ │
│  │  • Cache de identidades                                   │ │
│  │  • Exposición de Workload API (Unix Socket)              │ │
│  │  • Rotación automática de certificados                   │ │
│  │  • Integración con CSI Driver                            │ │
│  └────────────────────────────────────────────────────────────┘ │
│                              ↕                                   │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │              SPIFFE CSI DRIVER (DaemonSet)                 │ │
│  │  • Montaje del Unix Socket en pods                        │ │
│  │  • Gestión de volúmenes CSI                              │ │
│  │  • Path: /run/secrets/workload-spiffe-uds                │ │
│  └────────────────────────────────────────────────────────────┘ │
│                              ↕                                   │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │                    ISTIO CONTROL PLANE                     │ │
│  │                        (istiod)                            │ │
│  │  • Configuración del service mesh                         │ │
│  │  • Inyección de sidecars                                  │ │
│  │  • Distribución de configuración xDS                     │ │
│  │  • NO emite certificados (delegado a SPIRE)             │ │
│  └────────────────────────────────────────────────────────────┘ │
│                              ↕                                   │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │                    ISTIO DATA PLANE                        │ │
│  │                                                            │ │
│  │  ┌──────────────────────────────────────────────────────┐ │ │
│  │  │           ENVOY PROXY (istio-proxy)                  │ │ │
│  │  │  • Comunicación mTLS entre servicios                │ │ │
│  │  │  • Obtención de X.509-SVID vía SDS API              │ │ │
│  │  │  • Validación de certificados peer                  │ │ │
│  │  │  • Enforcement de políticas de tráfico              │ │ │
│  │  │  • Lee socket: /run/secrets/workload-spiffe-uds    │ │ │
│  │  └──────────────────────────────────────────────────────┘ │ │
│  │                                                            │ │
│  │  ┌──────────────────────────────────────────────────────┐ │ │
│  │  │              APPLICATION CONTAINER                   │ │ │
│  │  │  • Lógica de negocio                                │ │ │
│  │  │  • (Opcional) Solicitud de JWT-SVID vía Workload API│ │ │
│  │  │  • Acceso directo al socket SPIRE si necesario      │ │ │
│  │  └──────────────────────────────────────────────────────┘ │ │
│  └────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────┘
```

---

## 📋 Matriz de Responsabilidades

### 1️⃣ SPIRE SERVER

| Responsabilidad | Descripción | Alcance |
|----------------|-------------|---------|
| **Emisión de SVIDs** | Genera y firma X.509-SVIDs y JWT-SVIDs | Trust Domain completo |
| **Gestión de Trust Domain** | Define y mantiene `example.org` | Global |
| **Registro de Workloads** | Almacena entradas de registro (manual o automático) | Todos los workloads |
| **Atestación de Nodos** | Verifica identidad de nodos/agentes | Infraestructura |
| **Federación** | Gestiona trust bundles entre dominios | Multi-cluster |
| **Rotación de CA** | Maneja ciclo de vida de certificados raíz | Trust Domain |

**Configuración clave:**
```yaml
trustDomain: example.org
```

---

### 2️⃣ SPIRE CONTROLLER MANAGER

| Responsabilidad | Descripción | Alcance |
|----------------|-------------|---------|
| **Auto-registro** | Crea entradas SPIRE basadas en ClusterSPIFFEID | Kubernetes |
| **Sincronización K8s** | Observa pods, namespaces, service accounts | Cluster |
| **Gestión de CRDs** | Procesa ClusterSPIFFEID resources | Kubernetes API |
| **Selector Matching** | Aplica reglas de selección a workloads | Pods etiquetados |

**Ejemplo de configuración:**
```yaml
apiVersion: spire.spiffe.io/v1alpha1
kind: ClusterSPIFFEID
metadata:
  name: istio-sidecar-reg
spec:
  spiffeIDTemplate: "spiffe://{{ .TrustDomain }}/ns/{{ .PodMeta.Namespace }}/sa/{{ .PodSpec.ServiceAccountName }}"
  podSelector:
    matchLabels:
      spiffe.io/spire-managed-identity: "true"
```

---

### 3️⃣ SPIRE AGENT

| Responsabilidad | Descripción | Alcance |
|----------------|-------------|---------|
| **Atestación Local** | Verifica identidad de workloads en el nodo | Nodo local |
| **Cache de Identidades** | Almacena SVIDs para acceso rápido | Nodo local |
| **Workload API** | Expone Unix Socket para solicitudes de SVID | `/run/secrets/workload-spiffe-uds/socket` |
| **Rotación Automática** | Renueva certificados antes de expiración | Workloads locales |
| **Push a Envoy** | Envía X.509-SVIDs vía SDS API | Envoy proxies |

**Deployment:** DaemonSet (un agente por nodo)

---

### 4️⃣ SPIFFE CSI DRIVER

| Responsabilidad | Descripción | Alcance |
|----------------|-------------|---------|
| **Montaje de Socket** | Monta Unix Socket en pods | Pods con volumen CSI |
| **Gestión de Volúmenes** | Crea volúmenes CSI dinámicamente | Kubernetes |
| **Permisos** | Asegura acceso read-only al socket | Seguridad |

**Configuración en pod:**
```yaml
volumes:
  - name: workload-socket
    csi:
      driver: "csi.spiffe.io"
      readOnly: true
```

---

### 5️⃣ ISTIO CONTROL PLANE (istiod)

| Responsabilidad | Descripción | Alcance |
|----------------|-------------|---------|
| **Configuración Mesh** | Define políticas de tráfico, seguridad | Service Mesh |
| **Inyección de Sidecars** | Inyecta istio-proxy con template SPIRE | Pods anotados |
| **Distribución xDS** | Envía configuración a Envoy proxies | Data plane |
| **NO emite certificados** | Delega emisión a SPIRE | ⚠️ Cambio clave |
| **Service Discovery** | Mantiene registro de servicios | Cluster |

**Configuración clave:**
```yaml
meshConfig:
  trustDomain: example.org  # Debe coincidir con SPIRE
```

---

### 6️⃣ ISTIO DATA PLANE (Envoy/istio-proxy)

| Responsabilidad | Descripción | Alcance |
|----------------|-------------|---------|
| **mTLS Enforcement** | Establece conexiones TLS mutuas | Service-to-service |
| **Obtención de X.509-SVID** | Solicita certificados vía SDS API | Identidad propia |
| **Validación de Peers** | Verifica certificados de servicios remotos | Conexiones entrantes |
| **Traffic Management** | Aplica routing, retries, timeouts | Tráfico L7 |
| **Telemetría** | Genera métricas, logs, traces | Observabilidad |

**Flujo de obtención de identidad:**
```
Envoy → Unix Socket → SPIRE Agent → X.509-SVID
```

---

### 7️⃣ APPLICATION CONTAINER

| Responsabilidad | Descripción | Alcance |
|----------------|-------------|---------|
| **Lógica de Negocio** | Funcionalidad de la aplicación | Aplicación |
| **JWT-SVID (Opcional)** | Solicita JWT tokens para autenticación API | Aplicación |
| **Workload API Client** | Usa librería SPIFFE para acceder al socket | Aplicación |

**Uso de JWT-SVID (opcional):**
```go
// Ejemplo conceptual
client := workloadapi.New()
jwtSVID, err := client.FetchJWTSVID(ctx, audience)
```

---

## 🔄 Flujo de Emisión de Identidad

### Para X.509-SVID (mTLS en Istio):

```
1. Pod inicia con label: spiffe.io/spire-managed-identity: "true"
2. SPIRE Controller Manager detecta el pod
3. Crea entrada de registro en SPIRE Server
4. SPIRE Agent atesta el workload
5. SPIRE Server emite X.509-SVID
6. SPIRE Agent cachea el certificado
7. Envoy solicita certificado vía SDS API
8. SPIRE Agent entrega X.509-SVID a Envoy
9. Envoy usa certificado para mTLS
10. Rotación automática antes de expiración
```

### Para JWT-SVID (autenticación de aplicación):

```
1. Aplicación necesita autenticarse con API externa
2. Aplicación llama a Workload API vía socket
3. SPIRE Agent valida la identidad del proceso
4. SPIRE Server genera JWT-SVID firmado
5. Aplicación recibe JWT token
6. Aplicación usa JWT como Bearer token
7. Servicio remoto valida JWT con JWKS de SPIRE
```

---

## 🎯 Responsabilidades por Tipo de SVID

| Tipo | Emisor | Consumidor | Uso Principal | TTL |
|------|--------|------------|---------------|-----|
| **X.509-SVID** | SPIRE Server | Envoy (istio-proxy) | mTLS service-to-service | Configurable (default: 1h) |
| **JWT-SVID** | SPIRE Server | Application Container | Autenticación API/HTTP | Configurable (default: 5m) |

---

## ⚙️ Configuración Requerida por Componente

### Usuario/Operador debe configurar:

1. **SPIRE Server:**
   - Trust domain
   - Node attestation plugins
   - Datastore (SQL)

2. **ClusterSPIFFEID:**
   - Selectores de pods
   - Template de SPIFFE ID
   - Namespace scope

3. **Istio:**
   - Template de sidecar con volumen CSI
   - Trust domain (debe coincidir con SPIRE)
   - Annotations en pods: `inject.istio.io/templates: "sidecar,spire"`

4. **Workloads:**
   - Label: `spiffe.io/spire-managed-identity: "true"`
   - Volumen CSI montado
   - (Opcional) Cliente Workload API para JWT-SVID

---

## 🔐 Separación de Responsabilidades: Istio vs SPIRE

| Función | Sin SPIRE (Istio solo) | Con SPIRE |
|---------|------------------------|-----------|
| **Emisión de certificados** | Istio CA (citadel) | SPIRE Server |
| **Atestación de workloads** | K8s SA + Namespace | SPIRE (múltiples plugins) |
| **Atestación de nodos** | No disponible | SPIRE Agent |
| **Rotación de certificados** | Istio CA | SPIRE Agent |
| **Trust domain management** | Istio | SPIRE |
| **Federación** | Limitada | SPIRE (nativa) |
| **JWT tokens** | Istio JWT | SPIRE JWT-SVID |
| **mTLS enforcement** | Envoy | Envoy (sin cambios) |
| **Service mesh policies** | Istio | Istio (sin cambios) |

---

## 📌 Puntos Clave

1. **SPIRE reemplaza a Istio CA** - Istio ya no emite certificados
2. **Envoy sigue siendo el proxy** - No cambia su rol en el data plane
3. **Atestación más robusta** - SPIRE ofrece múltiples métodos de verificación
4. **X.509 para mTLS** - Manejado automáticamente por Envoy + SPIRE
5. **JWT para aplicaciones** - Requiere integración explícita en el código
6. **Registro obligatorio** - Workloads sin registro no obtienen identidad
7. **Trust domain único** - Debe ser consistente entre SPIRE e Istio

---

## 🚨 Consideraciones Importantes

- **Orden de instalación:** SPIRE primero, luego Istio
- **Dependencia crítica:** Sin SPIRE Agent, los pods no arrancan
- **Labels obligatorios:** `spiffe.io/spire-managed-identity: "true"`
- **Socket path:** `/run/secrets/workload-spiffe-uds/socket`
- **Trust domain:** Debe coincidir en SPIRE e Istio
- **Federación:** Configurar `default_all_bundles_name: ROOTCA` en SPIRE Agent
