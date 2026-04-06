#!/bin/bash
# Run this from your site_smp project root
# Prerequisites: npm install -g netlify-cli (if not already installed)

set -e
echo "🌱 PlantCare — Netlify Deploy"
echo ""

# Check netlify CLI is available
if ! command -v netlify &> /dev/null; then
  echo "📦 Installing Netlify CLI..."
  npm install -g netlify-cli
fi

# Link to existing site (reads .netlify/state.json automatically since siteId is already there)
echo "🔗 Site ID: 05213c9f-c5bf-4fb1-a8b8-33a6529cb964"
echo ""

# Build and deploy
echo "🔨 Building React app..."
npm run build

echo ""
echo "🚀 Deploying to Netlify..."
netlify deploy --prod --dir=build --site=05213c9f-c5bf-4fb1-a8b8-33a6529cb964

echo ""
echo "✅ Done! Your site is live at https://plantcare-monitoring.netlify.app"
