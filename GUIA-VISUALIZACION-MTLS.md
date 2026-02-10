# Guía para Visualizar mTLS en Acción

## 🎯 OBJETIVO
Demostrar visualmente que el mTLS está funcionando con certificados SPIRE entre los servicios.

---

## 🔧 CONFIGURACIÓN PARA PUERTO 443

### 1. Actualizar Gateway para soportar HTTPS + mTLS
```bash
# El archivo 02-istio-gateway-nlb.yaml ya está actualizado con:
# - Puerto 8080: HTTP
# - Puerto 8443: HTTPS con ISTIO_MUTUAL (mTLS)

kubectl apply -f nlb-mtls-poc/02-istio-gateway-nlb.yaml
```

### 2. Verificar que el servicio de Istio tenga puerto 443
```bash
# Verificar puertos actuales
kubectl get svc istio-ingressgateway -n istio-system

# Si no tiene puerto 443, agregarlo:
kubectl patch svc istio-ingressgateway -n istio-system -p '
{
  "spec": {
    "ports": [
      {"name":"status-port","port":15021,"protocol":"TCP","targetPort":15021},
      {"name":"http2","port":80,"protocol":"TCP","targetPort":8080},
      {"name":"https","port":443,"protocol":"TCP","targetPort":8443}
    ]
  }
}'
```

---

## 👁️ MÉTODOS DE VISUALIZACIÓN

### MÉTODO 1: Certificados SPIFFE (Más Visual)

#### Ver certificados en el cliente:
```bash
CLIENT_POD=$(kubectl get pods -n test-client -l app=test-client -o jsonpath='{.items[0].metadata.name}')

# Listar certificados SPIFFE
kubectl exec -n test-client $CLIENT_POD -c istio-proxy -- \
  ls -la /var/run/secrets/workload-spiffe-credentials/

# Ver identidad SPIFFE del cliente
kubectl exec -n test-client $CLIENT_POD -c istio-proxy -- \
  cat /var/run/secrets/workload-spiffe-credentials/svid.pem | \
  openssl x509 -text -noout | grep -A 5 "Subject Alternative Name"
```

**Resultado esperado:**
```
DNS:test-client-sa.test-client.svc.cluster.local
URI:spiffe://example.org/ns/test-client/sa/test-client-sa
```

#### Ver certificados en el servicio 2048:
```bash
SERVICE_POD=$(kubectl get pods -n game-2048 -l app.kubernetes.io/name=app-2048 -o jsonpath='{.items[0].metadata.name}')

# Ver identidad SPIFFE del servicio
kubectl exec -n game-2048 $SERVICE_POD -c istio-proxy -- \
  cat /var/run/secrets/workload-spiffe-credentials/svid.pem | \
  openssl x509 -text -noout | grep -A 5 "Subject Alternative Name"
```

**Resultado esperado:**
```
DNS:default.game-2048.svc.cluster.local
URI:spiffe://example.org/ns/game-2048/sa/default
```

### MÉTODO 2: Logs de mTLS en Tiempo Real

#### Terminal 1 - Logs del cliente:
```bash
kubectl logs -n test-client $CLIENT_POD -c istio-proxy -f
```

#### Terminal 2 - Logs del servicio:
```bash
kubectl logs -n game-2048 $SERVICE_POD -c istio-proxy -f
```

#### Terminal 3 - Ejecutar requests:
```bash
# Ejecutar múltiples requests para ver logs
for i in {1..5}; do
  kubectl exec -n test-client $CLIENT_POD -c curl -- \
    curl -s http://2048.pocarqnube.com > /dev/null
  echo "Request $i enviado"
  sleep 2
done
```

**En los logs verás:**
- Handshakes TLS
- Validación de certificados
- Identidades SPIFFE siendo verificadas

### MÉTODO 3: Métricas de Envoy (Técnico)

#### Ver estadísticas TLS del Gateway:
```bash
kubectl exec -n istio-system -l app=istio-ingressgateway -- \
  curl -s localhost:15000/stats | grep -E "(tls|ssl|mtls|spiffe)"
```

#### Ver configuración de clusters con mTLS:
```bash
kubectl exec -n istio-system -l app=istio-ingressgateway -- \
  curl -s localhost:15000/config_dump | \
  jq '.configs[2].dynamic_active_clusters[] | select(.cluster.transport_socket.typed_config.common_tls_context)'
```

### MÉTODO 4: Script Automatizado

```bash
# Ejecutar script de verificación visual
bash nlb-mtls-poc/verificar-mtls-visual.sh
```

---

## 🔍 PRUEBAS ESPECÍFICAS PARA mTLS

### PRUEBA A: HTTP vs HTTPS
```bash
# HTTP (puerto 80) - funciona
kubectl exec -n test-client $CLIENT_POD -c curl -- \
  curl -s -o /dev/null -w 'HTTP: %{http_code}\n' http://2048.pocarqnube.com

# HTTPS (puerto 443) - requiere mTLS
kubectl exec -n test-client $CLIENT_POD -c curl -- \
  curl -s -o /dev/null -w 'HTTPS: %{http_code}\n' -k https://2048.pocarqnube.com
```

### PRUEBA B: Sin sidecar vs Con sidecar
```bash
# Crear pod SIN sidecar para comparar
kubectl run test-no-sidecar --image=curlimages/curl -n default -- sleep 3600

# Probar desde pod sin sidecar (debe fallar mTLS)
kubectl exec test-no-sidecar -n default -- \
  curl -s -o /dev/null -w 'Sin sidecar: %{http_code}\n' \
  http://service-2048.game-2048.svc.cluster.local

# Probar desde pod con sidecar (debe funcionar)
kubectl exec -n test-client $CLIENT_POD -c curl -- \
  curl -s -o /dev/null -w 'Con sidecar: %{http_code}\n' \
  http://service-2048.game-2048.svc.cluster.local
```

### PRUEBA C: Verificar Trust Domain
```bash
# Ver trust domain en certificados
kubectl exec -n test-client $CLIENT_POD -c istio-proxy -- \
  cat /var/run/secrets/workload-spiffe-credentials/svid.pem | \
  openssl x509 -text -noout | grep "spiffe://example.org"
```

---

## 📊 INDICADORES VISUALES DE mTLS FUNCIONANDO

### ✅ SEÑALES POSITIVAS:

1. **Certificados SPIFFE presentes:**
   - `/var/run/secrets/workload-spiffe-credentials/svid.pem` existe
   - Contiene URI: `spiffe://example.org/ns/.../sa/...`

2. **Logs muestran handshakes TLS:**
   ```
   [info] TLS handshake completed
   [debug] Peer certificate validated
   ```

3. **Métricas Envoy muestran conexiones TLS:**
   ```
   cluster.outbound|80||service-2048.game-2048.svc.cluster.local.ssl.handshake: 5
   ```

4. **Requests funcionan entre pods con sidecar:**
   - HTTP 200 entre test-client y service-2048
   - HTTP 403/503 desde pods sin sidecar

### ❌ SEÑALES DE PROBLEMAS:

1. **Sin certificados SPIFFE:**
   - Directorio vacío o no existe
   - Error: "No such file or directory"

2. **Logs muestran errores TLS:**
   ```
   [error] TLS handshake failed
   [warning] Certificate validation failed
   ```

3. **Conexiones fallan:**
   - HTTP 503 Service Unavailable
   - HTTP 000 Connection refused

---

## 🎬 DEMOSTRACIÓN EN VIVO

### Script para demostración:
```bash
#!/bin/bash
echo "🎯 DEMOSTRACIÓN mTLS CON SPIRE + ISTIO"
echo "======================================"

# 1. Mostrar identidades
echo "1️⃣ Identidades SPIFFE:"
kubectl exec -n test-client $CLIENT_POD -c istio-proxy -- \
  cat /var/run/secrets/workload-spiffe-credentials/svid.pem | \
  openssl x509 -text -noout | grep "URI:spiffe"

# 2. Ejecutar request con logs
echo "2️⃣ Ejecutando request con mTLS..."
kubectl exec -n test-client $CLIENT_POD -c curl -- \
  curl -v http://2048.pocarqnube.com 2>&1 | head -20

# 3. Mostrar métricas
echo "3️⃣ Métricas de conexiones TLS:"
kubectl exec -n istio-system -l app=istio-ingressgateway -- \
  curl -s localhost:15000/stats | grep "ssl.handshake" | head -5

echo "✅ mTLS funcionando con certificados SPIRE!"
```

---

## 🔧 TROUBLESHOOTING VISUAL

### Si no ves certificados SPIFFE:
```bash
# Verificar SPIRE Server
kubectl get pods -n spire-server
kubectl logs -n spire-server spire-server-0 -c spire-server --tail=20

# Verificar ClusterSPIFFEID
kubectl get clusterspiffeid
kubectl describe clusterspiffeid test-client-spiffe
```

### Si mTLS no funciona:
```bash
# Verificar PeerAuthentication
kubectl get peerauthentication -n game-2048

# Verificar sidecars
kubectl get pods -n test-client -o jsonpath='{.items[0].spec.containers[*].name}'
kubectl get pods -n game-2048 -o jsonpath='{.items[0].spec.containers[*].name}'
```

La clave está en los **certificados SPIFFE** y los **logs de handshake TLS** - esos son los indicadores más visuales de que mTLS está funcionando! 🔐