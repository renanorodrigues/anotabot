module AnotaBot
  class Poller
    def self.start
      TelegramBotService.start_polling
    end
  end
end
