# AnotaBot 🤖🍳

A Telegram bot that uses AI to store and search culinary recipes. Send voice messages or text commands, and AnotaBot will transcribe, understand, and manage your recipe collection.

## About

AnotaBot is a Telegram-powered culinary assistant that helps you save, search, and organize recipes using natural language. Simply send a voice note or text message describing a recipe, and the bot will structure and persist it in the database for later retrieval.

**Key features:**
- 🎤 Voice message transcription via faster-whisper (Wyoming protocol)
- 🧠 AI-powered recipe understanding via RubyLLM
- 🔍 Search recipes by name or description
- 💾 Persistent storage with PostgreSQL
- ⚡ 24h caching with Redis for fast repeated queries
- 📝 Structured JSON recipe storage

## Technology and Libs

**Core stack:**
- **Ruby 3.3** — Programming language
- **Ruby on Rails 8** — Web framework
- **Puma** — Application server
- **PostgreSQL 15** — Primary database
- **Redis 7** — Cache layer (cache-aside pattern)
- **Docker & Docker Compose** — Container orchestration
- **ffmpeg** — Audio format conversion (OGA → PCM)

**Key gems:**
| Gem | Purpose |
|-----|---------|
| `telegram-bot-ruby` | Telegram Bot API integration |
| `ruby_llm` | LLM orchestration & tool calling |
| `rspec-rails` | Unit testing framework |
| `factory_bot_rails` | Test data factories |
| `dotenv-rails` | Environment variable management |
| `webmock` | HTTP request mocking in tests |

**External services:**
| Service | Image | Purpose |
|---------|-------|---------|
| `whisper` | `linuxserver/faster-whisper` | Audio transcription via Wyoming protocol |
| `ollama` | (external) | LLM provider for recipe understanding |

## Architecture

### Project Structure

```
anotabot/
├── app/
│   ├── controllers/          # Rails controllers (API-only)
│   ├── models/               # ActiveRecord models
│   │   └── receita.rb        # Recipe domain model
│   └── services/             # Business logic layer
│       ├── llm/
│       │   ├── audio_transcriber.rb      # Transcription facade
│       │   └── recipe_orchestrator.rb    # LLM recipe orchestrator
│       ├── tools/
│       │   └── receita_tool.rb           # LLM tool for DB operations
│       ├── telegram_bot_service.rb       # Telegram polling & message handling
│       ├── prompt_repository.rb          # System prompt loader
│       └── wyoming_whisper_client.rb     # Wyoming protocol TCP client
├── config/
│   └── prompts/              # YAML system prompts for LLM agents
├── lib/
│   └── anota_bot/
│       └── poller.rb         # Bot polling entry point
└── spec/                     # RSpec test suite
    ├── models/
    ├── services/
    └── fixtures/
```

### Docker Services

```yaml
Services defined in docker-compose.yml:

┌─────────────┐     ┌─────────────┐     ┌──────────┐
│   botinho   │────▶│  telegram   │     │  whisper │
│ (polling)   │     │    API      │     │ (STT)    │
└──────┬──────┘     └─────────────┘     └──────────┘
       │
       ▼
┌─────────────┐     ┌──────────┐     ┌──────────┐
│     app     │────▶│  redis   │     │    db    │
│  (Rails 8)  │     │ (cache)  │     │ (pgsql)  │
└──────┬──────┘     └──────────┘     └──────────┘
       │
       ▼
┌─────────────┐
│   ollama    │
│ (external)  │
└─────────────┘
```

### Audio Transcription Flow

```
User sends voice note
    │
    ▼
Telegram Bot API (get file URL)
    │
    ▼
Download OGA file → Tempfile
    │
    ▼
ffmpeg: OGA → PCM (16kHz, 16-bit, mono)
    │
    ▼
WyomingWhisperClient → TCP → whisper:10300
    │
    ▼
Transcribed text → Llm::RecipeOrchestrator
    │
    ▼
Tool calling → ReceitaTool → PostgreSQL
```

### Environment Variables

```bash
# Telegram
BOT_TOKEN=your_telegram_bot_token

# Ollama (LLM provider)
OLLAMA_API_BASE=http://host.docker.internal:11434/v1
OLLAMA_TEXT_MODEL=qwen3:1.7b

# Whisper (audio transcription)
WHISPER_API_URL=http://whisper:10300
WHISPER_MODEL=medium          # tiny, base, small, medium, large-v3, distil-large-v3
WHISPER_LANG=pt               # pt for Brazilian Portuguese, auto for detection
```

## How to Test

### Prerequisites

- Docker & Docker Compose installed
- Ruby 3.3 (for local development outside Docker)

### Running Tests

```bash
# Run the full test suite via Docker
docker compose run --rm app bundle exec rspec

# Run a specific test file
docker compose run --rm app bundle exec rspec spec/services/telegram_bot_service_spec.rb

# Run with documentation output
docker compose run --rm app bundle exec rspec --format documentation

# Run with coverage (if configured)
docker compose run --rm app bundle exec rspec --format html --out coverage
```
