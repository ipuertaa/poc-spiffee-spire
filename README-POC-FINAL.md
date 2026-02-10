# POC: mTLS con SPIRE + Istio + NLB - Documentación Final

## Arquitectura del POC

```
Cliente (test-client namespace)
    ↓ mTLS automático (sidecar to sidecar)
DNS (2048.pocarqnube.com)
    ↓ 
NLB (puerto 80 → 8080)
    ↓
Istio Gateway (puerto 8080)
    ↓ mTLS automático (STRICT PeerAuthentication)
Servicio 2048 (game-2048 namespace)
    ✅ mTLS end-to-end funcionando
```

## Trust Domain
- **SPIRE**: `example.org`
- **Istio**: `example.org`
- ✅ **Alineados correctamente**

---

## ARCHIVOS ESENCIALES DEL POC

### 1. `00-setup-route53.sh`
**Función**: Configura el DNS público para el POC
**Qué hace**:
- Obtiene el DNS del NLB creado por AWS
- Busca la Hosted Zone de `pocarqnube.com` en Route53
- Crea un registro ALIAS: `2048.pocarqnube.com` → NLB DNS
- Espera a que el cambio se propague

**Por qué es importante**:
- Sin este DNS, no podríamos acceder al servicio desde fuera del cluster
- Permite que el cliente use un nombre amigable en lugar del DNS largo del NLB
- Simula un escenario real donde los servicios tienen nombres DNS públicos

**Cuándo ejecutar**: Después de crear el NLB (archivo 01)

---

### 2. `01-nlb-service.yaml`
**Función**: Crea el Network Load Balancer que expone Istio Gateway
**Qué hace**:
```yaml
# Crea un servicio tipo LoadBalancer
# Puerto 80 → targetPort 8080 (Gateway HTTP)
# Puerto 443 → targetPort 8443 (Gateway HTTPS)
# Tipo: NLB (Network Load Balancer)
# Esquema: internet-facing (público)
```

**Por qué es importante**:
- Es el punto de entrada desde internet al cluster
- NLB preserva la IP del cliente (importante para logs y seguridad)
- Mapea puertos externos (80/443) a puertos internos del Gateway (8080/8443)
- Permite acceso desde otros namespaces simulando tráfico "externo"

**Configuración clave**:
- `aws-load-balancer-type: external` - NLB moderno
- `aws-load-balancer-nlb-target-type: ip` - Mejor rendimiento
- `externalTrafficPolicy: Local` - Preserva IP del cliente

---

### 3. `02-istio-gateway-nlb.yaml`
**Función**: Configura el Gateway de Istio para recibir tráfico del NLB
**Qué hace**:
```yaml
# Escucha en puerto 8080 (HTTP)
# Acepta tráfico para 2048.pocarqnube.com
# Selector: istio=ingressgateway (pods del Gateway)
```

**Por qué es importante**:
- Define qué tráfico acepta Istio Gateway
- Especifica los hosts permitidos (2048.pocarqnube.com)
- Conecta el NLB con el mesh de Istio
- Puerto 8080 coincide con el targetPort del NLB

**Configuración clave**:
- `hosts: ["2048.pocarqnube.com"]` - Solo acepta este dominio
- `port: 8080` - Puerto interno del Gateway
- `protocol: HTTP` - Simplificado para el POC

---

### 4. `03-virtualservice-nlb.yaml`
**Función**: Define el enrutamiento desde el Gateway al servicio backend
**Qué hace**:
```yaml
# Enruta tráfico de 2048.pocarqnube.com
# Desde: Gateway (nlb-gateway)
# Hacia: service-2048.game-2048.svc.cluster.local:80
# Agrega header: x-served-by: istio-mtls-spire
```

**Por qué es importante**:
- Conecta el Gateway con el servicio real (2048 game)
- Define las reglas de enrutamiento (path matching)
- Permite que el tráfico fluya del mesh externo al interno
- El header personalizado confirma que pasó por Istio

**Configuración clave**:
- `gateways: [nlb-gateway]` - Usa el Gateway definido en archivo 02
- `host: service-2048.game-2048.svc.cluster.local` - FQDN del servicio
- `namespace: istio-system` - Mismo namespace que el Gateway

---

### 5. `05-test-client-deployment.yaml`
**Función**: Crea el cliente de prueba con identidades SPIFFE
**Qué hace**:
```yaml
# Namespace: test-client (con istio-injection=enabled)
# ServiceAccount: test-client-sa
# ClusterSPIFFEID: Identidades SPIRE para cliente y servicio
# Deployment: Pod con curl + sidecar de Istio
# PeerAuthentication: Fuerza mTLS STRICT en game-2048
```

**Por qué es importante**:
- Simula un cliente real consumiendo el servicio
- Tiene sidecar de Istio (mTLS automático)
- Define identidades SPIFFE para ambos extremos de la comunicación
- PeerAuthentication fuerza mTLS en el namespace del servicio
- Permite probar la conectividad end-to-end

**Configuración clave**:
- `spiffeIDTemplate: spiffe://example.org/ns/.../sa/...` - Identidad SPIRE
- `istio-injection: enabled` - Inyección automática de sidecar
- `mtls: mode: STRICT` - Fuerza mTLS en game-2048

---

## FLUJO DE DATOS COMPLETO

1. **Cliente ejecuta**: `curl http://2048.pocarqnube.com`
2. **DNS resuelve**: `2048.pocarqnube.com` → NLB IP
3. **NLB recibe**: Puerto 80 → reenvía a puerto 8080 del Gateway
4. **Gateway procesa**: Acepta tráfico para `2048.pocarqnube.com`
5. **VirtualService enruta**: Hacia `service-2048.game-2048.svc.cluster.local:80`
6. **mTLS automático**: Sidecar del Gateway ↔ Sidecar del servicio 2048
7. **Respuesta**: Servicio 2048 → Gateway → NLB → Cliente

## COMPONENTES DE SEGURIDAD

### SPIRE (Identidades)
- **Trust Domain**: `example.org`
- **Cliente**: `spiffe://example.org/ns/test-client/sa/test-client-sa`
- **Servicio**: `spiffe://example.org/ns/game-2048/sa/default`

### Istio (mTLS)
- **PeerAuthentication**: Modo STRICT en game-2048
- **Sidecars**: Inyectados automáticamente
- **Certificados**: Generados por SPIRE, usados por Istio

### Comunicación
- **Externa**: HTTP (Cliente → NLB → Gateway)
- **Interna**: mTLS (Gateway ↔ Servicio 2048)
- **Validación**: Certificados SPIRE en cada hop

---

## PREREQUISITOS

1. **Cluster EKS** funcionando
2. **SPIRE Server** desplegado y corriendo (trust domain: example.org)
3. **Istio** instalado y configurado (trust domain: example.org)
4. **Servicio 2048** desplegado en namespace `game-2048`
5. **Route53** con hosted zone `pocarqnube.com`
6. **AWS CLI** configurado con permisos para Route53 y ELB

## ORDEN DE EJECUCIÓN

1. `kubectl apply -f 01-nlb-service.yaml`
2. `bash 00-setup-route53.sh`
3. `kubectl apply -f 02-istio-gateway-nlb.yaml`
4. `kubectl apply -f 03-virtualservice-nlb.yaml`
5. `kubectl apply -f 05-test-client-deployment.yaml`
6. Ejecutar pruebas (ver sección siguiente)