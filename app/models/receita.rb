class Receita < ApplicationRecord
  validates :nome, presence: true
  validates :ingredientes, presence: true
  validates :preparo, presence: true

  def self.pesquisar(termo)
    return all if termo.blank?
    
    where('nome ILIKE :termo OR descricao ILIKE :termo', termo: "%#{termo}%")
  end
end
