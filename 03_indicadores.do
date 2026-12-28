*==============================================================
* PROYECTO : Pobreza monetaria en Cusco, ENAHO 2019 y 2025
* ARCHIVO  : 03_indicadores.do  (Entrega 2 - Unidad II)
* OBJETIVO : Deflactar el gasto y calcular indicadores ponderados
*==============================================================
clear all
set more off

global root  "C:/Users/LENOVO/Videos/Proyecto_Pobreza_Cusco"
global raw   "$root/datos_raw"
global clean "$root/datos_clean"
global out   "$root/outputs"

capture log close
log using "$out/bitacora_entrega2.log", replace text

*--------------------------------------------------------------
* PASO 1. DEFLACTOR OFICIAL DEL INEI PARA CUSCO
*--------------------------------------------------------------
global defl "$raw/1031-Modulo34/ConstVarGasto-Metodologia actualizada_2025/Gasto2025/Bases"
use "$defl/deflactores_base2025_new.dta", clear
describe

* Solo Cusco (dpto = 8) y los dos años del estudio
keep if dpto == 8 & inlist(aniorec, 2019, 2025)
list dpto aniorec i00

gen anio = aniorec
keep anio i00
label variable i00 "Deflactor temporal INEI, Cusco (base 2025 = 1)"
save "$clean/deflactor_cusco.dta", replace

*--------------------------------------------------------------
* PASO 2. GASTO PER CÁPITA REAL (soles de 2025)
*--------------------------------------------------------------
use "$clean/base_final_cusco.dta", clear
merge m:1 anio using "$clean/deflactor_cusco.dta"
tab _merge
assert _merge == 3
drop _merge

gen gasto_pc_real = gasto_pc / i00
label variable gasto_pc_real "Gasto per cápita mensual real (soles de 2025)"
gen log_gasto_pc_real = ln(gasto_pc_real)
label variable log_gasto_pc_real "Logaritmo del gasto per cápita real"

* Pobreza extrema (indicador adicional)
gen pobre_ext = (pobreza == 1) if !missing(pobreza)
label variable pobre_ext "Hogar en pobreza extrema"

save "$clean/base_unidad2.dta", replace

*--------------------------------------------------------------
* PASO 3. INDICADORES PONDERADOS
*--------------------------------------------------------------
svyset psu [pweight = factor07], strata(estrato_anio) singleunit(centered)

* 3a. Pobreza en HOGARES (% de hogares)
svy: mean pobre pobre_ext, over(anio)

* 3b. Pobreza en PERSONAS (comparable con la cifra oficial del INEI)
svyset psu [pweight = facpob], strata(estrato_anio) singleunit(centered)
svy: mean pobre pobre_ext, over(anio)
svyset psu [pweight = factor07], strata(estrato_anio) singleunit(centered)

* 3c. Pobreza por área (urbano / rural) y año
svy: mean pobre, over(anio rural)

* 3d. Gasto per cápita nominal y real: media y percentiles ponderados
tabstat gasto_pc gasto_pc_real [aw = factor07], by(anio) ///
        stat(mean p10 p25 p50 p75 p90) format(%9.1f)

* 3e. Variación porcentual 2019-2025 del gasto (nominal y real)
foreach v in gasto_pc gasto_pc_real {
    quietly summarize `v' [aw = factor07] if anio == 2019
    local m19 = r(mean)
    quietly summarize `v' [aw = factor07] if anio == 2025
    local m25 = r(mean)
    display "`v':  2019 = " %8.1f `m19' "   2025 = " %8.1f `m25' ///
            "   variación = " %6.1f 100*(`m25'/`m19' - 1) " %"
}

* 3f. Participaciones: composición de los hogares por área y educación del jefe
svy: proportion rural, over(anio)
svy: proportion educ_jefe, over(anio)

log close

*--------------------------------------------------------------
* PASO 4. DESIGUALDAD: COEFICIENTE DE GINI (gasto per cápita real)
*--------------------------------------------------------------
* Se pondera por PERSONAS (facpob): la desigualdad se mide entre personas
capture which ineqdeco
if _rc ssc install ineqdeco

foreach a in 2019 2025 {
    display _newline "================ Año `a' ================"
    ineqdeco gasto_pc_real [aw = facpob] if anio == `a'
    local gini`a' = r(gini)
}
display _newline "Gini 2019 = " %5.3f `gini2019' "   Gini 2025 = " %5.3f `gini2025' ///
        "   cambio = " %6.3f (`gini2025' - `gini2019')

*--------------------------------------------------------------
* PASO 5. VERIFICACIÓN: ¿la Sumaria 2025 trae otro factor de expansión?
*--------------------------------------------------------------
preserve
use "$raw/1031-Modulo34/sumaria-2025.dta", clear
lookfor factor
lookfor expansi
restore