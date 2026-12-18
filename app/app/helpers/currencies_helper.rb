module CurrenciesHelper
  # The 20 codes in WyrmsHoard::Currency's order, each as "EUR — €" (spec 038 AC-1.2).
  def currency_options = WyrmsHoard::Currency::SYMBOLS.map { |code, symbol| [ "#{code} — #{symbol.strip}", code ] }
end
