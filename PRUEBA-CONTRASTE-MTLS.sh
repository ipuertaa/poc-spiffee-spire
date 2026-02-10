#!/bin/bash
# PRUEBA DE CONTRASTE: Demostrar que mTLS funciona SOLO con sidecars
# Esta prueba muestra la diferencia entre pods CON y SIN sidecar

# Colores
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

echo -e "${BLUE}============================================${NC}"
echo -e "${BLUE}  PRUEBA DE CONTRASTE: mTLS CON vs SIN SIDECAR${NC}"
echo -e "${BLUE}============================================${NC}"
echo ""
echo -e "${CYAN}🎯 OBJETIVO: Demostrar que mTLS SOLO funciona con sidecars${NC}"
echo -e "${CYAN}📋 QUÉ VAMOS A PROBAR:${NC}"
echo "   1. Pod CON sidecar → Debe funcionar (mTLS automático)"
echo "   2. Pod SIN sidecar → Debe fallar (sin certificados mTLS)"
echo "   3. Comparar logs y errores"
echo ""

# PARTE 1: Crear pod SIN sidecar en namespace sin inyección
echo -e "${YELLOW}PASO 1: Creando pod SIN sidecar...${NC}"
echo -e "${CYAN}🔍 Comando: kubectl run test-no-mtls --image=curlimages/curl -n default${NC}"
echo -e "${CYAN}📝 EXPLICACIÓN: Namespace 'default' NO tiene istio-injection=enabled${NC}"

# Verificar que default no tiene inyección
echo "   Verificando namespace default (debe NO tener istio-injection):"
kubectl get namespace default --show-labels | grep -E "(istio-injection|NAME)" | sed 's/^/   /'

# Crear pod sin sidecar
kubectl delete pod test-no-mtls -n default --ignore-not-found=true
kubectl run test-no-mtls --image=curlimages/curl -n default -- sleep 3600

echo "   Esperando a que el pod esté listo..."
kubectl wait --for=condition=ready pod/test-no-mtls -n default --timeout=60s

echo ""
echo -e "${GREEN}✅ Pod SIN sidecar creado:${NC}"
kubectl get pod test-no-mtls -n default | sed 's/^/   /'
echo ""

# PARTE 2: Verificar pod CON sidecar
echo -e "${YELLOW}PASO 2: Verificando pod CON sidecar...${NC}"
CLIENT_POD=$(kubectl get pods -n test-client -l app=test-client -o jsonpath='{.items[0].metadata.name}')
echo -e "${CYAN}📝 EXPLICACIÓN: Namespace 'test-client' tiene istio-injection=enabled${NC}"

echo "   Verificando namespace test-client (debe tener istio-injection):"
kubectl get namespace test-client --show-labels | grep -E "(istio-injection|NAME)" | sed 's/^/   /'

echo ""
echo -e "${GREEN}✅ Pod CON sidecar:${NC}"
kubectl get pod $CLIENT_POD -n test-client | sed 's/^/   /'
echo ""

# PARTE 3: PRUEBA CRÍTICA - Conexión al servicio 2048
echo -e "${YELLOW}PASO 3: PRUEBA CRÍTICA - Conexión al servicio con mTLS STRICT...${NC}"
echo -e "${CYAN}🔍 Servicio objetivo: service-2048.game-2048.svc.cluster.local${NC}"
echo -e "${CYAN}📝 EXPLICACIÓN: Este servicio tiene PeerAuthentication STRICT (requiere mTLS)${NC}"

# Mostrar PeerAuthentication
echo "   Configuración de mTLS en game-2048:"
kubectl get peerauthentication -n game-2048 | sed 's/^/   /'
echo ""

# PRUEBA A: Pod SIN sidecar (debe fallar)
echo -e "${RED}🚫 PRUEBA A: Pod SIN sidecar intentando conectar...${NC}"
echo -e "${CYAN}🔍 Comando: kubectl exec test-no-mtls -- curl service-2048.game-2048.svc.cluster.local${NC}"
echo -e "${CYAN}📝 EXPECTATIVA: Debe FALLAR (sin certificados mTLS)${NC}"

NO_SIDECAR_RESULT=$(kubectl exec test-no-mtls -n default -- \
  curl -s -o /dev/null -w "%{http_code}" --connect-timeout 10 \
  http://service-2048.game-2048.svc.cluster.local 2>/dev/null || echo "TIMEOUT/ERROR")

echo -e "${RED}❌ Resultado SIN sidecar: $NO_SIDECAR_RESULT${NC}"

if [ "$NO_SIDECAR_RESULT" = "TIMEOUT/ERROR" ] || [ "$NO_SIDECAR_RESULT" = "000" ] || [ "$NO_SIDECAR_RESULT" = "503" ]; then
  echo -e "${GREEN}   ✅ FALLÓ como esperado - mTLS está funcionando${NC}"
  echo -e "${GREEN}   📋 Razón: Pod sin sidecar NO tiene certificados SPIRE${NC}"
else
  echo -e "${YELLOW}   ⚠ Conexión exitosa - verificar PeerAuthentication${NC}"
fi
echo ""

# PRUEBA B: Pod CON sidecar (debe funcionar)
echo -e "${GREEN}✅ PRUEBA B: Pod CON sidecar intentando conectar...${NC}"
echo -e "${CYAN}🔍 Comando: kubectl exec $CLIENT_POD -c curl -- curl service-2048.game-2048.svc.cluster.local${NC}"
echo -e "${CYAN}📝 EXPECTATIVA: Debe FUNCIONAR (con certificados mTLS)${NC}"

WITH_SIDECAR_RESULT=$(kubectl exec -n test-client $CLIENT_POD -c curl -- \
  curl -s -o /dev/null -w "%{http_code}" --connect-timeout 10 \
  http://service-2048.game-2048.svc.cluster.local)

echo -e "${GREEN}✅ Resultado CON sidecar: $WITH_SIDECAR_RESULT${NC}"

if [ "$WITH_SIDECAR_RESULT" = "200" ]; then
  echo -e "${GREEN}   ✅ FUNCIONÓ correctamente - mTLS negociado automáticamente${NC}"
  echo -e "${GREEN}   📋 Razón: Sidecar tiene certificados SPIRE válidos${NC}"
else
  echo -e "${RED}   ❌ Falló - revisar configuración de SPIRE/Istio${NC}"
fi
echo ""

# PARTE 4: Análisis detallado de errores
echo -e "${YELLOW}PASO 4: Análisis detallado de errores...${NC}"

echo -e "${RED}🔍 Error detallado del pod SIN sidecar:${NC}"
kubectl exec test-no-mtls -n default -- \
  curl -v --connect-timeout 5 \
  http://service-2048.game-2048.svc.cluster.local 2>&1 | head -15 | sed 's/^/   /' || echo "   Conexión falló completamente"
echo ""

echo -e "${GREEN}🔍 Logs del pod CON sidecar (últimas 5 líneas):${NC}"
kubectl logs -n test-client $CLIENT_POD -c istio-proxy --tail=5 | sed 's/^/   /'
echo ""

# PARTE 5: Verificar diferencias en containers
echo -e "${YELLOW}PASO 5: Verificando diferencias en containers...${NC}"

echo -e "${RED}📦 Containers en pod SIN sidecar:${NC}"
kubectl get pod test-no-mtls -n default -o jsonpath='{.spec.containers[*].name}' | sed 's/^/   /'
echo ""

echo -e "${GREEN}📦 Containers en pod CON sidecar:${NC}"
kubectl get pod $CLIENT_POD -n test-client -o jsonpath='{.spec.containers[*].name}' | sed 's/^/   /'
echo ""

# PARTE 6: Resumen de la prueba de contraste
echo -e "${BLUE}============================================${NC}"
echo -e "${BLUE}  RESUMEN DE PRUEBA DE CONTRASTE${NC}"
echo -e "${BLUE}============================================${NC}"
echo ""

echo -e "${CYAN}📊 RESULTADOS DE LA PRUEBA:${NC}"
echo -e "   Pod SIN sidecar → Resultado: ${RED}$NO_SIDECAR_RESULT${NC}"
echo -e "   Pod CON sidecar → Resultado: ${GREEN}$WITH_SIDECAR_RESULT${NC}"
echo ""

echo -e "${CYAN}🔍 ANÁLISIS:${NC}"
if [ "$NO_SIDECAR_RESULT" != "200" ] && [ "$WITH_SIDECAR_RESULT" = "200" ]; then
  echo -e "${GREEN}   ✅ PRUEBA EXITOSA: mTLS está funcionando correctamente${NC}"
  echo "   • Pod SIN sidecar: FALLÓ (sin certificados mTLS)"
  echo "   • Pod CON sidecar: FUNCIONÓ (con certificados SPIRE)"
  echo "   • PeerAuthentication STRICT está activo"
  echo "   • Solo sidecars pueden establecer mTLS"
elif [ "$NO_SIDECAR_RESULT" = "200" ] && [ "$WITH_SIDECAR_RESULT" = "200" ]; then
  echo -e "${YELLOW}   ⚠ AMBOS FUNCIONARON: PeerAuthentication puede no estar en STRICT${NC}"
  echo "   • Verificar: kubectl get peerauthentication -n game-2048"
  echo "   • Debe mostrar MODE: STRICT"
else
  echo -e "${RED}   ❌ PROBLEMA: Revisar configuración de SPIRE/Istio${NC}"
  echo "   • Verificar SPIRE Server funcionando"
  echo "   • Verificar ClusterSPIFFEID configurados"
  echo "   • Verificar sidecars inyectados correctamente"
fi
echo ""

echo -e "${CYAN}🎯 CONCLUSIÓN:${NC}"
echo "   Esta prueba demuestra que el mTLS con SPIRE está activo"
echo "   porque SOLO los pods con sidecars pueden conectar al servicio."
echo "   Los certificados SPIRE son requeridos para la autenticación mTLS."
echo ""

# Limpiar pod de prueba
echo -e "${YELLOW}🧹 Limpiando pod de prueba...${NC}"
kubectl delete pod test-no-mtls -n default --ignore-not-found=true
echo -e "${GREEN}✅ Limpieza completada${NC}"