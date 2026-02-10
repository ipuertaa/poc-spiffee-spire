#!/bin/bash
# Script para verificar visualmente que mTLS está funcionando

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  VERIFICACIÓN VISUAL DE mTLS${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# 1. Verificar certificados SPIFFE en el cliente
echo -e "${YELLOW}1. Certificados SPIFFE en el cliente:${NC}"
CLIENT_POD=$(kubectl get pods -n test-client -l app=test-client -o jsonpath='{.items[0].metadata.name}')
echo "Cliente: $CLIENT_POD"
echo ""

echo "📜 Certificados disponibles:"
kubectl exec -n test-client $CLIENT_POD -c istio-proxy -- \
  ls -la /var/run/secrets/workload-spiffe-credentials/ 2>/dev/null || \
  echo "❌ No se encontraron certificados SPIFFE"
echo ""

# 2. Ver identidad SPIFFE del cliente
echo -e "${YELLOW}2. Identidad SPIFFE del cliente:${NC}"
kubectl exec -n test-client $CLIENT_POD -c istio-proxy -- \
  cat /var/run/secrets/workload-spiffe-credentials/svid.pem 2>/dev/null | \
  openssl x509 -text -noout | grep -A 5 "Subject Alternative Name" || \
  echo "❌ No se pudo leer la identidad SPIFFE"
echo ""
# 3. Verificar certificados en el servicio 2048
echo -e "${YELLOW}3. Certificados SPIFFE en el servicio 2048:${NC}"
SERVICE_POD=$(kubectl get pods -n game-2048 -l app.kubernetes.io/name=app-2048 -o jsonpath='{.items[0].metadata.name}')
echo "Servicio: $SERVICE_POD"

kubectl exec -n game-2048 $SERVICE_POD -c istio-proxy -- \
  ls -la /var/run/secrets/workload-spiffe-credentials/ 2>/dev/null || \
  echo "❌ No se encontraron certificados SPIFFE en el servicio"
echo ""

# 4. Ver métricas de mTLS en tiempo real
echo -e "${YELLOW}4. Métricas de mTLS (Envoy stats):${NC}"
echo "🔍 Conexiones TLS en el Gateway:"
kubectl exec -n istio-system -l app=istio-ingressgateway -- \
  curl -s localhost:15000/stats | grep -E "(tls|ssl|mtls)" | head -10
echo ""

# 5. Logs de mTLS en tiempo real
echo -e "${YELLOW}5. Logs de mTLS en tiempo real:${NC}"
echo "📊 Ejecutando request y mostrando logs..."

# Ejecutar request en background
kubectl exec -n test-client $CLIENT_POD -c curl -- \
  curl -s http://2048.pocarqnube.com > /dev/null &

# Mostrar logs del sidecar del cliente
echo ""
echo -e "${GREEN}📋 Logs del sidecar del cliente (últimas 5 líneas):${NC}"
kubectl logs -n test-client $CLIENT_POD -c istio-proxy --tail=5

echo ""
echo -e "${GREEN}📋 Logs del sidecar del servicio (últimas 5 líneas):${NC}"
kubectl logs -n game-2048 $SERVICE_POD -c istio-proxy --tail=5

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  COMANDOS PARA MONITOREO CONTINUO${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "🔄 Ver logs en tiempo real del cliente:"
echo "kubectl logs -n test-client $CLIENT_POD -c istio-proxy -f"
echo ""
echo "🔄 Ver logs en tiempo real del servicio:"
echo "kubectl logs -n game-2048 $SERVICE_POD -c istio-proxy -f"
echo ""
echo "📊 Ver métricas de Envoy del Gateway:"
echo "kubectl exec -n istio-system -l app=istio-ingressgateway -- curl -s localhost:15000/stats | grep tls"
echo ""
echo "🔍 Ver configuración de mTLS:"
echo "kubectl exec -n istio-system -l app=istio-ingressgateway -- curl -s localhost:15000/config_dump | jq '.configs[2].dynamic_active_clusters'"