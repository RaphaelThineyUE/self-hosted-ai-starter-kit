#!/bin/bash
# Refactored Compose Setup Script

set -e

echo "🐳 Self-Hosted AI Starter Kit - Setup"
echo "===================================="

# Check if .env exists
if [ ! -f .env ]; then
    echo "❌ .env file not found!"
    echo "📋 Copy .env.example to .env and update with your values:"
    echo "   cp .env.example .env"
    exit 1
fi

# Generate secure keys if needed
if grep -q "change-me" .env; then
    echo "⚠️  WARNING: Found 'change-me' placeholders in .env"
    echo "📝 Please update .env with actual secrets before proceeding"
    exit 1
fi

echo "✅ .env configured"

# Create necessary directories
mkdir -p n8n/demo-data shared supabase/volumes/{db,api}

echo "📁 Created required directories"

# Check Docker and Docker Compose
if ! command -v docker &> /dev/null; then
    echo "❌ Docker not installed"
    exit 1
fi

if ! command -v docker compose &> /dev/null; then
    echo "❌ Docker Compose not installed"
    exit 1
fi

echo "✅ Docker and Docker Compose available"

# Pull latest images
echo "📦 Pulling latest images..."
docker compose -f docker-compose.refactored.yml pull

# Start with CPU profile (default)
PROFILE="${1:-cpu}"
echo "🚀 Starting services with profile: $PROFILE"

if [ "$PROFILE" = "cpu" ]; then
    docker compose -f docker-compose.refactored.yml --profile cpu up -d
elif [ "$PROFILE" = "gpu-nvidia" ]; then
    docker compose -f docker-compose.refactored.yml --profile gpu-nvidia up -d
elif [ "$PROFILE" = "gpu-amd" ]; then
    docker compose -f docker-compose.refactored.yml --profile gpu-amd up -d
else
    echo "❌ Unknown profile: $PROFILE"
    echo "   Supported: cpu, gpu-nvidia, gpu-amd"
    exit 1
fi

echo ""
echo "✅ Services started!"
echo ""
echo "📍 Service URLs:"
echo "   n8n:           http://localhost:5678"
echo "   Open WebUI:    http://localhost:3000"
echo "   Supabase API:  http://localhost:54321"
echo "   Supabase Studio: http://localhost:3001"
echo "   Qdrant:        http://localhost:6333"
echo ""
echo "⏳ Wait 10-15 seconds for all services to be healthy"
echo ""
echo "💡 To view logs:"
echo "   docker compose -f docker-compose.refactored.yml logs -f [service-name]"
echo ""
echo "💡 To stop all services:"
echo "   docker compose -f docker-compose.refactored.yml down"
