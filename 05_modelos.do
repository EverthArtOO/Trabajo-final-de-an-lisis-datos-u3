*==============================================================
* PROYECTO : Pobreza monetaria en Cusco, ENAHO 2019 y 2025
* ARCHIVO  : 05_modelos.do  (Entrega 2 - Unidad II)
* OBJETIVO : Pruebas de hipótesis y modelos de regresión
*==============================================================
clear all
set more off

global root  "C:/Users/LENOVO/Videos/Proyecto_Pobreza_Cusco"
global clean "$root/datos_clean"
global out   "$root/outputs"

capture log close
log using "$out/bitacora_modelos.log", replace text

capture which esttab
if _rc ssc install estout

use "$clean/base_unidad2.dta", clear
svyset psu [pweight = factor07], strata(estrato_anio) singleunit(centered)

*--------------------------------------------------------------
* PASO 7. PRUEBAS DE HIPÓTESIS (con diseño muestral)
*--------------------------------------------------------------
* Una regresión con una sola dummy equivale a una prueba de diferencia
* de medias/proporciones, pero respetando el diseño de la encuesta.
* H0: la diferencia es 0.  Se rechaza H0 si p < 0.05.

* 7a. ¿Cambió la pobreza (HOGARES) entre 2019 y 2025?
svy: regress pobre i.anio

* 7b. ¿Cambió la pobreza (PERSONAS) entre 2019 y 2025?
svyset psu [pweight = facpob], strata(estrato_anio) singleunit(centered)
svy: regress pobre i.anio

* 7b-bis. ¿Cambió la pobreza RURAL en PERSONAS?
svy, subpop(if rural == 1): regress pobre i.anio

svyset psu [pweight = factor07], strata(estrato_anio) singleunit(centered)

* 7c. ¿La pobreza rural es mayor que la urbana? (cada año)
svy, subpop(if anio == 2019): regress pobre i.rural
svy, subpop(if anio == 2025): regress pobre i.rural

* 7d. ¿Cambió la pobreza RURAL (hogares) entre 2019 y 2025?
svy, subpop(if rural == 1): regress pobre i.anio

* 7e. ¿Cambió el gasto per cápita REAL entre 2019 y 2025?
svy: regress gasto_pc_real i.anio

*--------------------------------------------------------------
* PASO 8. MODELOS DE REGRESIÓN
*--------------------------------------------------------------
* 8a. ¿H1 y H3 se superponen? (miembros por perceptor y tamaño del hogar)
correlate mieperho miembros_por_perceptor [aw = factor07]
quietly regress pobre miembros_por_perceptor mieperho rural i.educ_jefe i.anio [pw = factor07]
estat vif

* 8b. Modelo 1: regresión SIMPLE (probabilidad de ser pobre)
eststo m1: svy: regress pobre miembros_por_perceptor

* 8c. Modelo 2: regresión MÚLTIPLE (H1 a H4, controlando por año)
eststo m2: svy: regress pobre miembros_por_perceptor mieperho rural ///
                        i.educ_jefe i.anio

* 8d. Modelo 3: log del gasto per cápita real (semielasticidades)
eststo m3: svy: regress log_gasto_pc_real miembros_por_perceptor mieperho ///
                        rural i.educ_jefe i.anio
* Efecto exacto en % de las variables dummy: 100*(exp(b) - 1)
display "Rural:     " %6.1f 100*(exp(_b[rural]) - 1) " %"
display "Superior:  " %6.1f 100*(exp(_b[4.educ_jefe]) - 1) " %  (frente a sin nivel)"

* 8e. Robustez: Modelo 3 sin hogares atípicos
eststo m4: svy, subpop(if atipico == 0): regress log_gasto_pc_real ///
           miembros_por_perceptor mieperho rural i.educ_jefe i.anio

* 8f. Tabla de resultados para el informe (se abre en Word)
esttab m1 m2 m3 m4 using "$out/tabla_regresiones.rtf", replace      ///
       b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) r2 label nobaselevels ///
       mtitles("Pobre (simple)" "Pobre (múltiple)" "Log gasto real" "Log gasto sin atípicos") ///
       title("Determinantes de la pobreza y del gasto per cápita real, Cusco 2019-2025") ///
       addnotes("Errores estándar con diseño muestral (svy). Fuente: INEI - ENAHO 2019 y 2025.")

esttab m1 m2 m3 m4, se r2 label nobaselevels varwidth(32)

log close