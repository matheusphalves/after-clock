# Restrições de tempo: oscilador de 50 MHz.
create_clock -name clk -period 20.000 [get_ports clk]
derive_clock_uncertainty
# Entradas assíncronas (teclas, chaves, serial, PS/2) e saídas lentas não têm requisito de tempo.
set_false_path -from [get_ports {reset_n key_n[*] dip[*] uart_rx ps2_clk ps2_data run_sw instr_sw step_btn_n}]
