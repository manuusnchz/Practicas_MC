%option noyywrap

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAX_ZONES 50

/* Arrays para guardar los límites y los tiempos */
int zones[MAX_ZONES];
int num_zones = 0;
long time_in_zone[MAX_ZONES] = {0};

/* Variables para depuración */
int total_segundos = 0;
%}

%%

    /* REGLA 1: DETECTAR LÍMITES DE ZONA 
       Buscamos líneas que contengan "high_value=" que son las que definen los techos.
       El archivo tiene formato: "--- high_value=201=201 watts"
    */
.*high_value=[0-9]+ {
    char *p = strstr(yytext, "high_value=");
    if (p) {
        /* Saltamos "high_value=" (11 caracteres) */
        int val = atoi(p + 11);
        
        /* Guardamos el límite solo si es un valor razonable (evitar basura) */
        if (num_zones < MAX_ZONES) {
            zones[num_zones++] = val;
            printf("[CONFIG] Zona %d detectada: Limite superior %d W\n", num_zones, val);
        }
    }
}

    /* REGLA 2: DETECTAR POTENCIA Y CLASIFICAR
       Esta es la parte que ya te funcionaba, pero ahora con la lógica de zonas activa.
    */
.*power=[0-9]+ {
    char *p = strstr(yytext, "power=");
    if (p) {
        p += 6; /* Saltamos "power=" */
        int watts = atoi(p);
        
        /* Lógica de clasificación */
        int zone = 0;
        
        /* Solo intentamos clasificar si hemos leído zonas antes */
        if (num_zones > 0) {
            /* Mientras la potencia supere el límite de la zona actual, subimos a la siguiente */
            /* Ejemplo: Si watts=250 y Zone1_Limit=201 -> 250 > 201 -> zone++ (pasa a zona 2) */
            while (zone < num_zones && watts > zones[zone]) {
                zone++;
            }
            
            /* Corrección por seguridad: si supera el último límite (ej: 65534), 
               se queda en la última zona registrada */
            if (zone >= num_zones) zone = num_zones - 1;
        }

        /* Sumamos 1 segundo a la zona correspondiente */
        time_in_zone[zone]++;
        total_segundos++;
        
        /* Debug opcional (comentado para no ensuciar, descomenta si quieres ver línea a línea) */
        /* printf("[DATOS] %d W -> Zona %d\n", watts, zone + 1); */
    }
}

.|\n   { /* Ignorar el resto */ }

%%

int main() {
    /* Forzar salida inmediata en consola */
    setvbuf(stdout, NULL, _IONBF, 0);

    printf("=== ANALIZANDO ARCHIVO FIT (TEXTO) ===\n");
    printf("Leyendo configuración de zonas del archivo...\n");
    
    yylex();

    printf("\n=== RESUMEN FINAL (%d segundos analizados) ===\n", total_segundos);
    
    if (num_zones == 0) {
        printf("ERROR: No se detectaron zonas de potencia en el archivo.\n");
        printf("Asegurate de que las lineas 'high_value=' aparecen ANTES que los datos 'power='.\n");
    } else {
        for (int i = 0; i < num_zones; i++) {
            /* Mostramos el tiempo y el porcentaje */
            float porcentaje = 0.0;
            if (total_segundos > 0) porcentaje = (float)time_in_zone[i] * 100.0 / total_segundos;
            
            printf("Zona %d (Hasta %d W): \t%ld s \t(%.1f%%)\n", 
                   i+1, zones[i], time_in_zone[i], porcentaje);
        }
    }

    return 0;
}