#!/bin/bash

# ==========================================
# Автоматический деплой Pulse Dashboard (Traefik)
# ==========================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}   🚀 Деплой Pulse Dashboard (Traefik) ${NC}"
echo -e "${GREEN}========================================${NC}"

# ==========================================
# 1. Получение домена
# ==========================================

if [ -z "$DOMAIN" ]; then
    read -p "🌐 Введите доменное имя (например, vitwebsite.ru): " DOMAIN
fi
if [ -z "$DOMAIN" ]; then
    echo -e "${RED}❌ Домен не указан!${NC}"
    exit 1
fi

echo -e "${GREEN}✅ Домен: $DOMAIN${NC}"

# ==========================================
# 2. Проверка, что Traefik запущен и сеть существует
# ==========================================

echo -e "${YELLOW}🔍 Проверка Traefik и сети traefik-public...${NC}"

if ! docker network inspect traefik-public >/dev/null 2>&1; then
    echo -e "${RED}❌ Сеть traefik-public не найдена!${NC}"
    echo "Создайте её: docker network create traefik-public"
    exit 1
fi

if ! docker ps --format '{{.Names}}' | grep -q '^traefik$'; then
    echo -e "${RED}❌ Контейнер traefik не запущен!${NC}"
    echo "Запустите его: cd /opt/traefik && docker compose up -d"
    exit 1
fi

echo -e "${GREEN}✅ Traefik и сеть traefik-public на месте${NC}"

# ==========================================
# 3. Создание .env файла
# ==========================================

echo -e "${YELLOW}📝 Создание .env файла...${NC}"

DB_PASSWORD=$(openssl rand -base64 24 2>/dev/null || echo "StrongP@ssw0rd")
JWT_SECRET=$(openssl rand -base64 32 2>/dev/null || echo "super-secret-key")

cat > .env << EOF
# ===== ДОМЕН =====
DOMAIN=$DOMAIN

# ===== БАЗА ДАННЫХ =====
DB_USER=pulse_user
DB_PASSWORD=$DB_PASSWORD
DB_NAME=pulse_db

# ===== JWT =====
JWT_SECRET=$JWT_SECRET

# ===== ПОРТЫ (внутренние, наружу не публикуются) =====
BACKEND_PORT=8082
FRONTEND_PORT=8081
POSTGRES_PORT=5432
EOF

echo -e "${GREEN}✅ .env файл создан${NC}"

# ==========================================
# 4. Запуск контейнеров
# ==========================================

echo -e "${YELLOW}🛠️  Сборка и запуск контейнеров...${NC}"
docker compose build --no-cache
docker compose up -d

# ==========================================
# 5. Ожидание готовности (Traefik + Let's Encrypt)
# ==========================================

echo -e "${YELLOW}⏳ Ожидание запуска сервисов и выпуска сертификата...${NC}"
sleep 30

# ==========================================
# 6. Проверка работы
# ==========================================

echo -e "${YELLOW}🔍 Проверка работы...${NC}"

RESPONSE=$(curl -s -X POST https://$DOMAIN/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"login":"admin","password":"admin123"}' 2>/dev/null)

if echo "$RESPONSE" | grep -q "token"; then
    echo -e "${GREEN}✅ Система успешно запущена!${NC}"
    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}  🌐 Сайт: https://$DOMAIN${NC}"
    echo -e "${GREEN}  👤 Логин: admin${NC}"
    echo -e "${GREEN}  🔑 Пароль: admin123${NC}"
    echo -e "${GREEN}========================================${NC}"
else
    echo -e "${YELLOW}⚠️  API не отвечает. Проверьте логи:${NC}"
    echo "  docker compose logs backend --tail=30"
    echo "  docker compose logs traefik -f   # но traefik теперь в /opt/traefik"
    echo "  cd /opt/traefik && docker compose logs -f traefik"
    echo ""
    echo "Если сертификат ещё не выпущен, подождите 1-2 минуты и повторите проверку."
fi

echo ""
echo -e "${GREEN}✅ Деплой завершён!${NC}"
echo ""
echo "📋 Полезные команды:"
echo "  docker compose logs -f backend   - логи backend"
echo "  docker compose down              - остановка Pulse"
echo "  docker compose restart           - перезапуск Pulse"
echo "  cd /opt/traefik && docker compose logs -f traefik   - логи Traefik"
echo ""
echo -e "${GREEN}🌐 Откройте сайт: https://$DOMAIN${NC}"