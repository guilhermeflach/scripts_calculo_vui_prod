-- ============================================================================
-- SCRIPT 3 (PRODUÇÃO): Calcula VU_i e VR + conferência
-- ============================================================================

UPDATE MAM.ouro.avm_apto_lote6
SET
    vu_i = CASE
        WHEN vu_apartamento IS NOT NULL
         AND fa   IS NOT NULL
         AND fp   IS NOT NULL
         AND fng  IS NOT NULL
         AND fns  IS NOT NULL
         AND fnwc IS NOT NULL
        THEN vu_apartamento * fa * fp * fng * fns * fnwc
        ELSE NULL
    END,
    vr_anuncio = CASE
        WHEN vu_apartamento IS NOT NULL
         AND fa   IS NOT NULL
         AND fp   IS NOT NULL
         AND fng  IS NOT NULL
         AND fns  IS NOT NULL
         AND fnwc IS NOT NULL
         AND area IS NOT NULL
         AND area > 0
        THEN (vu_apartamento * fa * fp * fng * fns * fnwc) * area
        ELSE NULL
    END;

-- ----------------------------------------------------------------------------
-- CONFERÊNCIA DO SCRIPT 3 (Preenchimento, nulos e faixas de valor)
-- ----------------------------------------------------------------------------
SELECT
    COUNT(*) AS total_registros,
    COUNT(vu_i) AS com_vu_i,
    COUNT(*) - COUNT(vu_i) AS sem_vu_i,
    COUNT(vr_anuncio) AS com_vr_anuncio,
    COUNT(*) - COUNT(vr_anuncio) AS sem_vr_anuncio,
    ROUND(MIN(vu_i)::numeric, 2) AS min_vu_i,
    ROUND(MAX(vu_i)::numeric, 2) AS max_vu_i,
    ROUND(MIN(vr_anuncio)::numeric, 2) AS min_vr_anuncio,
    ROUND(MAX(vr_anuncio)::numeric, 2) AS max_vr_anuncio
FROM MAM.ouro.avm_apto_lote6;

-- Diagnóstico rápido: por que registros ficaram com vu_i NULL?
SELECT
    COUNT(*) FILTER (WHERE vu_apartamento IS NULL) AS falta_vu_apartamento,
    COUNT(*) FILTER (WHERE fa IS NULL)             AS falta_fa,
    COUNT(*) FILTER (WHERE fp IS NULL)             AS falta_fp,
    COUNT(*) FILTER (WHERE fng IS NULL)            AS falta_fng,
    COUNT(*) FILTER (WHERE fns IS NULL)            AS falta_fns,
    COUNT(*) FILTER (WHERE fnwc IS NULL)           AS falta_fnwc
FROM MAM.ouro.avm_apto_lote6
WHERE vu_i IS NULL;