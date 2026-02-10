# Guía de Pruebas Paso a Paso - POC mTLS

## PREREQUISITOS ANTES DE EMPEZAR

### 1. Verificar que SPIRE está funcionando
```bash
kubectl get pods -n spire-server
# Debe mostrar: spire-server-0 (2/2 Running)
```

### 2. Verificar que Istio está funcionando
```bash
kubectl get pods -n istio-system -l app=istiod
# Debe mostrar: istiod-xxx (1/1 Running)
```

### 3. Verificar que el servicio 2048 existe
```bash
kubectl get svc -n game-2048
# Debe mostrar: service-2048
```

### 4. Verificar trust domains alineados
```bash
# SPIRE trust domain
kubectl get configmap spire-server -n spire-server -o yaml | grep trust_domain
# Debe mostrar: "trust_domain": "example.org"

# Istio trust domain  
kubectl get configmap istio -n istio-system -o yaml | grep trustDomain
# Debe mostrar: trustDomain: example.org
```

---

## PASO 1: DESPLEGAR EL NLB

### Ejecutar:
```bash
kubectl apply -f nlb-mtls-poc/01-nlb-service.yaml
```

### Verificar:
```bash
# Esperar a que el NLB esté listo (2-3 minutos)
kubectl get svc istio-ingressgateway-nlb -n istio-system

# Cuando esté listo, debe mostrar un EXTERNAL-IP (DNS del NLB)
# Ejemplo: k8s-istiosys-istioing-xxx.elb.us-east-1.amazonaws.com
```

### ¿Qué hace este paso?
- Crea un Network Load Balancer en AWS
- Expone el Istio Gateway al internet
- Mapea puerto 80 → 8080 (Gateway HTTP)
- Mapea puerto 443 → 8443 (Gateway HTTPS, no usado en este POC)

---

## PASO 2: CONFIGURAR DNS EN ROUTE53

### Ejecutar:
```bash
bash nlb-mtls-poc/00-setup-route53.sh
```

### Verificar:
```bash
# Verificar que el DNS resuelve
dig 2048.pocarqnube.com

# Debe mostrar el IP del NLB en la respuesta
```

### ¿Qué hace este paso?
- Obtiene automáticamente el DNS del NLB
- Crea un registro ALIAS en Route53: 2048.pocarqnube.com → NLB
- Espera a que el cambio DNS se propague
- Permite acceso público con nombre amigable

---

## PASO 3: CONFIGURAR ISTIO GATEWAY

### Ejecutar:
```bash
kubectl apply -f nlb-mtls-poc/02-istio-gateway-nlb.yaml
```

### Verificar:
```bash
kubectl get gateway.networking.istio.io -n istio-system
# Debe mostrar: nlb-gateway

# Ver detalles
kubectl describe gateway.networking.istio.io nlb-gateway -n istio-system
```

### ¿Qué hace este paso?
- Configura Istio Gateway para aceptar tráfico en puerto 8080
- Define que solo acepta tráfico para 2048.pocarqnube.com
- Conecta el NLB con el mesh de Istio

---

## PASO 4: CONFIGURAR ENRUTAMIENTO

### Ejecutar:
```bash
kubectl apply -f nlb-mtls-poc/03-virtualservice-nlb.yaml
```

### Verificar:
```bash
kubectl get virtualservice -n istio-system
# Debe mostrar: vs-2048-nlb

# Ver detalles
kubectl describe virtualservice vs-2048-nlb -n istio-system
```

### ¿Qué hace este paso?
- Define cómo enrutar el tráfico desde el Gateway al servicio 2048
- Conecta 2048.pocarqnube.com con service-2048.game-2048.svc.cluster.local
- Agrega header personalizado para confirmar el paso por Istio

---

## PASO 5: HABILITAR SIDECARS EN EL SERVICIO 2048

### Ejecutar:
```bash
# Habilitar inyección de sidecar
kubectl label namespace game-2048 istio-injection=enabled --overwrite

# Reiniciar pods para inyectar sidecars
kubectl rollout restart deployment deployment-2048 -n game-2048

# Esperar a que estén listos
kubectl rollout status deployment deployment-2048 -n game-2048
```

### Verificar:
```bash
kubectl get pods -n game-2048
# Todos los pods deben mostrar 2/2 (app + sidecar)
```

### ¿Qué hace este paso?
- Inyecta sidecars de Istio en los pods del servicio 2048
- Habilita mTLS automático para el servicio
- Permite que el servicio participe en el mesh de Istio

---

## PASO 6: DESPLEGAR CLIENTE DE PRUEBA

### Ejecutar:
```bash
kubectl apply -f nlb-mtls-poc/05-test-client-deployment.yaml
```

### Verificar:
```bash
# Verificar que el cliente está listo
kubectl get pods -n test-client
# Debe mostrar: test-client-xxx (2/2 Running)

# Verificar identidades SPIFFE
kubectl get clusterspiffeid
# Debe mostrar: test-client-spiffe, game-2048-spiffe

# Verificar PeerAuthentication
kubectl get peerauthentication -n game-2048
# Debe mostrar: game-2048-mtls (MODE: STRICT)
```

### ¿Qué hace este paso?
- Crea namespace test-client con inyección de sidecar habilitada
- Despliega cliente con curl + sidecar de Istio
- Define identidades SPIFFE para cliente y servicio
- Configura mTLS STRICT en el namespace del servicio 2048

---

## PASO 7: EJECUTAR PRUEBAS

### Obtener nombre del pod cliente:
```bash
CLIENT_POD=$(kubectl get pods -n test-client -l app=test-client -o jsonpath='{.items[0].metadata.name}')
echo "Cliente: $CLIENT_POD"
```

### PRUEBA 1: Conexión directa dentro del mesh
```bash
kubectl exec -n test-client $CLIENT_POD -c curl -- \
  curl -s -o /dev/null -w 'HTTP Code: %{http_code}\n' \
  http://service-2048.game-2048.svc.cluster.local
```
**Resultado esperado**: `HTTP Code: 200`
**¿Qué prueba?**: mTLS automático entre sidecars dentro del mesh

### PRUEBA 2: Conexión via DNS público (NLB)
```bash
kubectl exec -n test-client $CLIENT_POD -c curl -- \
  curl -s -o /dev/null -w 'HTTP Code: %{http_code}\n' \
  http://2048.pocarqnube.com
```
**Resultado esperado**: `HTTP Code: 200`
**¿Qué prueba?**: Flujo completo Cliente → DNS → NLB → Gateway → Servicio

### PRUEBA 3: Verificar header personalizado
```bash
kubectl exec -n test-client $CLIENT_POD -c curl -- \
  curl -s -I http://2048.pocarqnube.com | grep x-served-by
```
**Resultado esperado**: `x-served-by: istio-mtls-spire`
**¿Qué prueba?**: Que el tráfico pasó por el VirtualService de Istio

### PRUEBA 4: Verificar mTLS con logs
```bash
# Ver logs del sidecar del cliente
kubectl logs -n test-client $CLIENT_POD -c istio-proxy --tail=10

# Ver logs del sidecar del servicio 2048
kubectl logs -n game-2048 -l app.kubernetes.io/name=app-2048 -c istio-proxy --tail=10
```
**¿Qué prueba?**: Certificados SPIRE siendo usados para mTLS

---

## INTERPRETACIÓN DE RESULTADOS

### ✅ TODO FUNCIONA SI:
- **Prueba 1**: HTTP 200 (mTLS interno funciona)
- **Prueba 2**: HTTP 200 (flujo completo funciona)
- **Prueba 3**: Header presente (enrutamiento correcto)
- **Prueba 4**: Logs muestran certificados SPIRE

### ❌ PROBLEMAS COMUNES:

#### HTTP 503 en Prueba 2:
- **Causa**: VirtualService no encuentra el servicio backend
- **Solución**: Verificar que el FQDN sea correcto en el VirtualService

#### HTTP 000 o timeout:
- **Causa**: DNS no resuelve o NLB no está listo
- **Solución**: Verificar `dig 2048.pocarqnube.com` y estado del NLB

#### Pods 1/2 en lugar de 2/2:
- **Causa**: Sidecar no se inyectó
- **Solución**: Verificar label `istio-injection=enabled` y reiniciar pods

#### mTLS falla:
- **Causa**: Trust domains no alineados o SPIRE no funciona
- **Solución**: Verificar trust domains y estado de SPIRE Server

---

## LIMPIEZA (OPCIONAL)

```bash
# Eliminar cliente de prueba
kubectl delete -f nlb-mtls-poc/05-test-client-deployment.yaml

# Eliminar configuración de Istio
kubectl delete -f nlb-mtls-poc/03-virtualservice-nlb.yaml
kubectl delete -f nlb-mtls-poc/02-istio-gateway-nlb.yaml

# Eliminar NLB
kubectl delete -f nlb-mtls-poc/01-nlb-service.yaml

# Nota: El DNS en Route53 debe eliminarse manualmente
```

---

## ARQUITECTURA FINAL FUNCIONANDO

```
test-client pod (sidecar: istio-proxy)
    ↓ mTLS (certificados SPIRE)
    ↓ curl http://2048.pocarqnube.com
    ↓
DNS Route53: 2048.pocarqnube.com
    ↓ resuelve a
    ↓
AWS NLB: puerto 80 → 8080
    ↓
Istio Gateway: puerto 8080, host: 2048.pocarqnube.com
    ↓
VirtualService: enruta a service-2048.game-2048.svc.cluster.local:80
    ↓ mTLS automático (PeerAuthentication STRICT)
    ↓
game-2048 pods (sidecar: istio-proxy)
    ✅ Respuesta HTTP 200 con header x-served-by: istio-mtls-spire
```

**Trust Domain**: `example.org` (SPIRE e Istio alineados)
**mTLS**: End-to-end usando certificados SPIRE
**Resultado**: Comunicación segura entre namespaces via NLB público