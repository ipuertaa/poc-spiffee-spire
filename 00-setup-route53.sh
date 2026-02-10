#!/bin/bash
# Script para crear registro DNS en Route53
# Crea: 2048.pocarqnube.com → NLB

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

INSECURE="--insecure-skip-tls-verify=true"
DOMAIN="2048.pocarqnube.com"
ZONE_NAME="pocarqnube.com"

echo -e "${BLUE}"
echo "╔════════════════════════════════════════════════════════════╗"
echo "║     Configuración de DNS en Route53                        ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo -e "${NC}"

# Verificar que AWS CLI está instalado
if ! command -v aws &> /dev/null; then
    echo -e "${RED}Error: AWS CLI no está instalado${NC}"
    echo "Instala AWS CLI: https://aws.amazon.com/cli/"
    exit 1
fi

echo ""
echo -e "${YELLOW}Paso 1: Obtener DNS del NLB${NC}"
echo ""

# Esperar a que el NLB esté listo
echo "Esperando a que el NLB esté provisionado..."
sleep 10

NLB_DNS=""
for i in {1..30}; do
    NLB_DNS=$(kubectl get svc istio-ingressgateway-nlb -n istio-system \
      -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' \
      $INSECURE 2>/dev/null || echo "")
    
    if [ -n "$NLB_DNS" ]; then
        echo -e "${GREEN}✓ DNS del NLB obtenido: $NLB_DNS${NC}"
        break
    fi
    
    echo "Intento $i/30: Esperando DNS del NLB..."
    sleep 10
done

if [ -z "$NLB_DNS" ]; then
    echo -e "${RED}Error: No se pudo obtener el DNS del NLB${NC}"
    echo "Verifica que el servicio esté creado:"
    echo "kubectl get svc istio-ingressgateway-nlb -n istio-system $INSECURE"
    exit 1
fi

echo ""
echo -e "${YELLOW}Paso 2: Buscar Hosted Zone de Route53${NC}"
echo ""

# Obtener el Hosted Zone ID
HOSTED_ZONE_ID=$(aws route53 list-hosted-zones-by-name \
  --dns-name "$ZONE_NAME" \
  --query "HostedZones[?Name=='${ZONE_NAME}.'].Id" \
  --output text | cut -d'/' -f3)

if [ -z "$HOSTED_ZONE_ID" ]; then
    echo -e "${RED}Error: No se encontró la Hosted Zone para $ZONE_NAME${NC}"
    echo "Zonas disponibles:"
    aws route53 list-hosted-zones --query "HostedZones[*].[Name,Id]" --output table
    exit 1
fi

echo -e "${GREEN}✓ Hosted Zone encontrada: $HOSTED_ZONE_ID${NC}"

echo ""
echo -e "${YELLOW}Paso 3: Crear registro ALIAS en Route53${NC}"
echo ""

# Obtener el Hosted Zone ID del NLB (necesario para ALIAS)
NLB_HOSTED_ZONE_ID=$(aws elbv2 describe-load-balancers \
  --query "LoadBalancers[?DNSName=='$NLB_DNS'].CanonicalHostedZoneId" \
  --output text 2>/dev/null || echo "")

if [ -z "$NLB_HOSTED_ZONE_ID" ]; then
    echo -e "${YELLOW}No se pudo obtener el Hosted Zone ID del NLB automáticamente${NC}"
    echo "Usando Hosted Zone ID estándar para NLB en us-east-1: Z26RNL4JYFTOTI"
    NLB_HOSTED_ZONE_ID="Z26RNL4JYFTOTI"
fi

echo "Hosted Zone ID del NLB: $NLB_HOSTED_ZONE_ID"

# Crear el archivo JSON para el cambio
cat > /tmp/route53-change.json <<EOF
{
  "Comment": "Crear registro ALIAS para 2048.pocarqnube.com apuntando al NLB",
  "Changes": [
    {
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "$DOMAIN",
        "Type": "A",
        "AliasTarget": {
          "HostedZoneId": "$NLB_HOSTED_ZONE_ID",
          "DNSName": "$NLB_DNS",
          "EvaluateTargetHealth": true
        }
      }
    }
  ]
}
EOF

echo ""
echo "Configuración del registro DNS:"
cat /tmp/route53-change.json

echo ""
echo -e "${YELLOW}Aplicando cambio en Route53...${NC}"

CHANGE_ID=$(aws route53 change-resource-record-sets \
  --hosted-zone-id "$HOSTED_ZONE_ID" \
  --change-batch file:///tmp/route53-change.json \
  --query "ChangeInfo.Id" \
  --output text)

if [ -z "$CHANGE_ID" ]; then
    echo -e "${RED}Error: No se pudo crear el registro DNS${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Cambio creado: $CHANGE_ID${NC}"

echo ""
echo -e "${YELLOW}Esperando a que el cambio se propague...${NC}"

aws route53 wait resource-record-sets-changed --id "$CHANGE_ID"

echo -e "${GREEN}✓ Cambio propagado exitosamente${NC}"

# Limpiar archivo temporal
rm -f /tmp/route53-change.json

echo ""
echo -e "${BLUE}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║              DNS CONFIGURADO EXITOSAMENTE                  ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${GREEN}Registro DNS creado:${NC}"
echo "  Dominio: $DOMAIN"
echo "  Tipo: A (ALIAS)"
echo "  Destino: $NLB_DNS"
echo ""
echo -e "${YELLOW}Nota: La propagación DNS puede tomar unos minutos adicionales${NC}"
echo ""
echo "Verifica la resolución DNS:"
echo "  dig $DOMAIN"
echo "  nslookup $DOMAIN"
echo ""
echo "Prueba de conectividad:"
echo "  curl -k https://$DOMAIN"
echo ""
