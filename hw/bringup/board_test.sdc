# Oscilador de 50 MHz da placa
create_clock -name clk -period 20.000 [get_ports clk]
derive_clock_uncertainty
