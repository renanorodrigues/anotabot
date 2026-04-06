FactoryBot.define do
  factory :receita do
    nome { "Crepioca" }
    descricao { "Ovo com tapioca" }
    ingredientes { { "itens" => [ { "nome" => "ovo" }, { "nome" => "goma" } ] } }
    preparo { "Bata um ovo com duas colheres de goma de tapioca" }
  end
end
