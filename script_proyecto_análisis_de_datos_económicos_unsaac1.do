*DESARROLLO DE LA ACTIVIDAD DE LA PRIMERA UNIDAD
* Unidad de analisis: el hogar (cada fila es un hogar)
*
* Variable dependiente  : pobre (1 = hogar pobre, 0 = no pobre). 
* Variables explicativas: mieperho / log_mieperho (tamano del hogar),
*                         miembros_por_perceptor (carga por perceptor),
*                         rural (area de residencia).
* Variable auxiliar     : log_gasto_pc (log del gasto per capita mensual). Se
*                         usa para describir el bienestar del hogar y como
*                         control; NO es la variable dependiente.
*
* ESTRUCTURA DEL REPOSITORIO
*   /data_raw    datos originales del INEI (zip y carpeta descomprimida)
*   /data_clean  base depurada (.dta) y diccionario_variables.xlsx
*   este do-file y bitacora_entrega1.log (registro de la ultima ejecucion)
*   La carpeta temporal tmp_utf8 se crea y se borra sola: no va al repositorio.
*
* USO DEL ARCHIVO 
*   1) CAMBIAR LA DIRECCIÓN DEL ARCHIVO, ES NECESARIO QUE SU PERSONA CREE
* UNA NUEVA CARPETA, Y COPIE LA DIRECCIÓN DE ESTA EN "global ruta" (seccion 0).
*EN EL QUE A SU COSTADO, APARAECE "D:\Unsaac", EL CAMBIO SUCEDE DENTRO DE 
*ESAS COMILLAS
*  
*==============================================================================

*------------------------------------------------------------------------------
* 0. CONFIGURACION Y BITACORA
*------------------------------------------------------------------------------
version 14
clear all
set more off

* >>> CAMBIAR SOLO ESTA LINEA a la carpeta donde esta el proyecto 
* .DO, SE DEBE CAMBIAR LA DIRECCIÓN "D:\Unsaac"
global ruta   "D:\Unsaac"

global raw    "$ruta/data_raw"      // datos originales (NO se modifican)
global clean  "$ruta/data_clean"    // base final depurada y diccionario
global tmputf "$ruta/tmp_utf8"      // carpeta temporal para la conversion UTF-8

capture mkdir "$raw"
capture mkdir "$clean"

* La bitacora (log) registra todo lo que hace el script y sus resultados
capture log close
log using "$ruta/bitacora_entrega1.log", replace text
display "Bitacora generada el `c(current_date)' a las `c(current_time)'"


*------------------------------------------------------------------------------
* 0.1 PROGRAMAS AUXILIARES (se definen aqui y se usan mas abajo)
*------------------------------------------------------------------------------
* borrar_carpeta: borra una carpeta con todo su contenido (subcarpetas
* incluidas) usando solo comandos nativos de Stata (funciona en Windows y Mac).
capture program drop borrar_carpeta
program define borrar_carpeta
    args carpeta
    capture local subs : dir "`carpeta'" dirs "*"
    foreach s of local subs {
        if !inlist("`s'", ".", "..") {
            borrar_carpeta "`carpeta'/`s'"
        }
    }
    capture local arch : dir "`carpeta'" files "*"
    foreach f of local arch {
        capture erase "`carpeta'/`f'"
    }
    capture rmdir "`carpeta'"
end

* r.
capture program drop renombrar_anio
program define renombrar_anio
    unab todas : _all
    local v1 : word 1 of `todas'
    local v2 : word 2 of `todas'
    if "`v2'" == "mes" & "`v1'" != "anio" {
        capture rename `v1' anio
        if _rc display as error "No se pudo renombrar la variable del anio (se deja igual)."
    }
end


*------------------------------------------------------------------------------
* 1. DESCARGA / IMPORTACION NATIVA DEL ARCHIVO
*------------------------------------------------------------------------------
* 1.1 Descarga automatica desde el portal de microdatos del INEI

local url  "https://proyectos.inei.gob.pe/iinei/srienaho/descarga/STATA/687-Modulo34.zip"
local zipf "$raw/687-Modulo34.zip"

* Metodo 1: paquete comunitario sriinei (SSC). Opciones segun "help sriinei".
capture confirm file "`zipf'"
if _rc {
    capture which sriinei
    if _rc {
        capture ssc install sriinei, replace
    }
    capture noisily sriinei, codigo(687) modulo(34) tipo(stata) destino("$raw") nounzip
}

* Metodo 2: comando copy nativo de Stata
capture confirm file "`zipf'"
if _rc {
    display "Metodo 2: copy nativo de Stata"
    capture noisily copy "`url'" "`zipf'", replace
}

* Metodo 3 (solo Windows): PowerShell
capture confirm file "`zipf'"
if _rc & "`c(os)'" == "Windows" {
    display "Metodo 3: PowerShell"
    capture noisily shell powershell -NoProfile -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; Invoke-WebRequest -Uri '`url'' -OutFile '`zipf''"
}

capture confirm file "`zipf'"
if _rc {
    display as error "Fallo la descarga automatica. Descargar a mano el zip"
    display as error "(portal INEI > Microdatos > ENAHO 2019 anual > Sumarias)"
    display as error "y guardarlo en data_raw con el nombre 687-Modulo34.zip"
}
else {
    display "Zip disponible en data_raw: `zipf'"
}

* 1.2 Descompresion del zip dentro de data_raw
cd "$raw"
capture confirm file "687-Modulo34.zip"
if _rc {
    display as error "Falta el archivo 687-Modulo34.zip en la carpeta data_raw"
    exit 601
}
unzipfile "687-Modulo34.zip", replace
cd "$ruta"

* 1.3 Conversion a UTF-8 (codificacion)
local srcdir "$raw/687-Modulo34"
borrar_carpeta "$tmputf"
capture noisily {
    capture mkdir "$tmputf"
    copy "`srcdir'/sumaria-2019.dta" "$tmputf/sumaria-2019.dta", replace
    capture copy "`srcdir'/sumaria-2019-12g.dta" "$tmputf/sumaria-2019-12g.dta", replace
    cd "$tmputf"
    unicode encoding set latin1
    unicode analyze *.dta
    unicode translate *.dta
}
local rc_utf = _rc
cd "$ruta"
if `rc_utf' == 0 {
    local srcdir "$tmputf"
    display "Archivos convertidos a UTF-8: se usan las copias de tmp_utf8"
}
else {
    display as error "No se pudo convertir a UTF-8: se usan los archivos originales"
}

* 1.4 Importacion del archivo .dta (formato nativo de Stata)
use "`srcdir'/sumaria-2019.dta", clear

display "Hogares en la base nacional: " _N
describe, short


*------------------------------------------------------------------------------
* 2. CODIFICACION Y TIPO DE VARIABLES CLAVE
*------------------------------------------------------------------------------
* La conversion de los archivos a UTF-8 ya se hizo en la seccion 1.3.
* Aqui solo se corrige el nombre de la variable del anio (ver renombrar_anio
* en la seccion 0.1). Si en otra entrega se importa un .csv, la codificacion
* se declara al importar:  import delimited ..., encoding("UTF-8")
renombrar_anio

quietly ds, has(type string)
display "Variables de texto: `r(varlist)'"

* Variables que usa este script: verificar que existan antes de seguir
foreach v in conglome vivienda hogar ubigeo estrato factor07 pobreza ///
             gashog2d mieperho percepho {
    capture confirm variable `v'
    if _rc {
        display as error "No existe la variable `v'. Revisar el diccionario 2019."
        exit 111
    }
}

* ubigeo debe ser texto de 6 digitos (ej. 080101) para poder extraer el depto.
capture confirm string variable ubigeo
if _rc {
    tostring ubigeo, replace format(%06.0f)
}


*------------------------------------------------------------------------------
* 3. FILTRO TERRITORIAL: REGION CUSCO (UBIGEO 08) Y RESTRICCION DE LA MUESTRA
*------------------------------------------------------------------------------
gen depto = substr(ubigeo, 1, 2)
keep if depto == "08"
drop depto
display "Hogares de Cusco: " _N

*------------------------------------------------------------------------------
* 4. DUPLICADOS
*------------------------------------------------------------------------------
* La llave unica de un hogar es conglome + vivienda + hogar
duplicates report conglome vivienda hogar
duplicates tag conglome vivienda hogar, gen(dup)
count if dup > 0
display "Hogares duplicados encontrados: " r(N)
duplicates drop conglome vivienda hogar, force
drop dup
isid conglome vivienda hogar      // confirma que la llave ya es unica


*------------------------------------------------------------------------------
* 5. FUSION HORIZONTAL (merge) CON LA BASE DE GASTOS POR 12 GRUPOS
*------------------------------------------------------------------------------
local f12 "`srcdir'/sumaria-2019-12g.dta"
local nuevas ""
capture confirm file "`f12'"
if _rc == 0 {
    unab vars_master : _all
    tempfile g12
    preserve
        use "`f12'", clear
        renombrar_anio
        unab vars_using : _all
        local nuevas : list vars_using - vars_master
        local n_nuevas : word count `nuevas'
        display "Variables nuevas que aporta la base de 12 grupos: `n_nuevas'"
        keep conglome vivienda hogar `nuevas'
        save `g12'
    restore
    merge 1:1 conglome vivienda hogar using `g12', keep(master match) gen(_m12g)
    tab _m12g
    drop _m12g
    * Lista de las variables incorporadas (nombre y etiqueta) para la bitacora
    if "`nuevas'" != "" describe `nuevas'
}
else {
    display as error "No se encontro sumaria-2019-12g.dta: se omite la fusion."
}


*------------------------------------------------------------------------------
* 6. VALORES PERDIDOS E INCONSISTENCIAS
*------------------------------------------------------------------------------
misstable summarize pobreza gashog2d mieperho percepho estrato factor07

count if missing(pobreza) | missing(gashog2d) | missing(mieperho)
display "Hogares con perdidos en variables clave: " r(N)
drop if missing(pobreza) | missing(gashog2d) | missing(mieperho)

* Inconsistencias: miembros <= 0 o gasto <= 0 no permiten calcular per capita
* ni logaritmos
count if mieperho <= 0 | gashog2d <= 0
display "Hogares con miembros o gasto no positivos: " r(N)
drop if mieperho <= 0 | gashog2d <= 0


*------------------------------------------------------------------------------
* 7. TRANSFORMACIONES (variables per capita, logaritmicas y dummies)
*------------------------------------------------------------------------------
* 7.1 Variable dependiente. pobreza: 1 = pobre extremo, 2 = pobre no extremo,
*     3 = no pobre
gen pobre         = (pobreza == 1 | pobreza == 2)
gen pobre_extremo = (pobreza == 1)

* 7.2 Gasto per capita MENSUAL (gashog2d es anual): soles por persona al mes
gen gasto_pc_mensual = gashog2d / (12 * mieperho)
gen log_gasto_pc     = ln(gasto_pc_mensual)

* 7.3 Variables explicativas del hogar
gen log_mieperho = ln(mieperho)
gen miembros_por_perceptor = mieperho / percepho if percepho > 0
gen rural = (estrato >= 6) if !missing(estrato)     // estratos 6-8 = rural

* 7.4 Variable derivada de la fusion (seccion 5): 
local galim ""
if `"`galim'"' != "" {
    capture gen sh_alimentos = (`galim') / gashog2d
    if _rc == 0 label variable sh_alimentos "Participacion del gasto en alimentos en el gasto total"
    else display as error "Revisar el local galim: no se pudo crear sh_alimentos."
}

* 7.5 Valores atipicos del gasto per capita
quietly summarize gasto_pc_mensual, detail
display "Gasto pc mensual - media: " r(mean) "  mediana: " r(p50)
_pctile gasto_pc_mensual, p(1 99)
local p1  = r(r1)
local p99 = r(r2)
gen atipico_gasto = (gasto_pc_mensual < `p1' | gasto_pc_mensual > `p99')
count if atipico_gasto == 1
display "Hogares marcados como atipicos en gasto pc: " r(N)

gen gasto_pc_w = min(max(gasto_pc_mensual, `p1'), `p99') if !missing(gasto_pc_mensual)
gen log_gasto_pc_w = ln(gasto_pc_w)

* 7.6 Etiquetas
capture label variable anio         "Anio de la encuesta"
label variable pobre                "Hogar pobre (1 = pobre, 0 = no pobre)"
label variable pobre_extremo        "Hogar en pobreza extrema (1 = si)"
label variable gasto_pc_mensual     "Gasto per capita mensual (soles)"
label variable log_gasto_pc         "Log. natural del gasto per capita mensual"
label variable log_mieperho         "Log. natural del numero de miembros"
label variable miembros_por_perceptor "Miembros del hogar por perceptor de ingreso"
label variable rural                "Hogar en area rural (1 = rural, 0 = urbano)"
label variable atipico_gasto        "Gasto pc fuera del rango p1-p99 (1 = atipico)"
label variable gasto_pc_w           "Gasto pc mensual winsorizado p1-p99 (soles)"
label variable log_gasto_pc_w       "Log. natural del gasto pc winsorizado"
label define lpobre 0 "No pobre" 1 "Pobre"
label values pobre lpobre


*------------------------------------------------------------------------------
* 8. DECLARACION DEL DISENO MUESTRAL (FACTORES DE EXPANSION)
*------------------------------------------------------------------------------
* conglome = unidad primaria de muestreo (UPM); estrato = estrato geografico;
* factor07 = factor de expansion del hogar (modulo Sumarias).
* singleunit(centered) evita errores al trabajar solo con Cusco.
* Nota 1: lo ortodoxo es declarar el diseño con la muestra nacional y usar
*   subpop() para Cusco. Aqui se trabaja solo con Cusco porque la ENAHO anual
*   es representativa a nivel departamental, por lo que el efecto sobre los
*   errores estandar deberia ser pequeno.
* Nota 2: "svy: mean pobre" estima la proporcion de HOGARES pobres. Para la
*   tasa de pobreza de PERSONAS (la que publica el INEI) el peso es
*   factor07 * mieperho.
svyset conglome [pweight = factor07], strata(estrato) singleunit(centered)
svydescribe

* Verificacion rapida del diseno: proporcion estimada de hogares pobres
svy: mean pobre


*------------------------------------------------------------------------------
* 9. GUARDADO DE LA BASE DEPURADA
*------------------------------------------------------------------------------
order conglome vivienda hogar ubigeo estrato factor07 pobreza pobre        ///
      pobre_extremo gashog2d gasto_pc_mensual log_gasto_pc gasto_pc_w      ///
      log_gasto_pc_w atipico_gasto mieperho log_mieperho percepho          ///
      miembros_por_perceptor rural
compress
label data "ENAHO 2019 - Sumarias - hogares de Cusco - base depurada"
save "$clean/enaho2019_cusco_hogares.dta", replace
display "Base final: " _N " hogares"


*------------------------------------------------------------------------------
* 10. DICCIONARIO DE VARIABLES (diccionario_variables.xlsx)
*------------------------------------------------------------------------------
local creadas pobre pobre_extremo gasto_pc_mensual log_gasto_pc gasto_pc_w ///
              log_gasto_pc_w log_mieperho miembros_por_perceptor rural      ///
              atipico_gasto sh_alimentos
preserve
    describe, replace clear
    gen unidad = ""
    gen fuente = "INEI - ENAHO 2019, Sumaria (modulo 34)"
    foreach v of local nuevas {
        quietly replace fuente = "INEI - ENAHO 2019, Sumaria 12 grupos (modulo 34)" if name == "`v'"
    }
    foreach v of local creadas {
        quietly replace fuente = "Elaboracion propia (este script)" if name == "`v'"
    }
    quietly {
        replace unidad = "Dummy (0/1)"              if inlist(name, "pobre", "pobre_extremo", "rural", "atipico_gasto")
        replace unidad = "Categorias (1-3)"         if name == "pobreza"
        replace unidad = "Soles por persona al mes" if inlist(name, "gasto_pc_mensual", "gasto_pc_w")
        replace unidad = "Logaritmo natural"        if inlist(name, "log_gasto_pc", "log_gasto_pc_w", "log_mieperho")
        replace unidad = "Soles al anio"            if name == "gashog2d"
        replace unidad = "Personas"                 if inlist(name, "mieperho", "percepho")
        replace unidad = "Personas por perceptor"   if name == "miembros_por_perceptor"
        replace unidad = "Proporcion (0 a 1)"       if name == "sh_alimentos"
        replace unidad = "Hogares que representa"   if name == "factor07"
        replace unidad = "Codigo"                   if inlist(name, "conglome", "vivienda", "hogar", "ubigeo", "estrato")
    }
    export excel using "$clean/diccionario_variables.xlsx", firstrow(variables) replace
restore


*------------------------------------------------------------------------------
* FIN
*------------------------------------------------------------------------------
* Se borra la carpeta temporal tmp_utf8 (no forma parte del repositorio)
borrar_carpeta "$tmputf"
display "Script terminado sin errores."
log close
