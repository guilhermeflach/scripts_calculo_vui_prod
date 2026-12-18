-- ============================================================================
-- SCRIPT 2 (PRODUÇÃO): Calcula os fatores (FA, FP, FNG, FNS, FNWC) sem fallback
-- ============================================================================

UPDATE MAM.ouro.avm_apto_lote6
SET
    fa = CASE
        WHEN area IS NOT NULL AND area > 0
        THEN POWER(area / 100.0, -0.12)
        ELSE NULL
    END,
    fp = CASE
        WHEN LOWER(TRIM(padrao_imovel)) = 'baixo' THEN 0.65
        WHEN LOWER(TRIM(padrao_imovel)) IN ('médio', 'medio') THEN 1.00
        WHEN LOWER(TRIM(padrao_imovel)) = 'alto' THEN 1.54
        ELSE NULL
    END,
    fng = CASE
        WHEN num_vagas_garagem IS NOT NULL
        THEN POWER(1.03, num_vagas_garagem - 2)
        ELSE NULL
    END,
    fns = CASE
        WHEN num_suites IS NOT NULL
        THEN POWER(1.04, num_suites - 1)
        ELSE NULL
    END,
    fnwc = CASE
        WHEN num_banheiros IS NOT NULL
        THEN POWER(1.01, num_banheiros - 2)
        ELSE NULL
    END;

-- ----------------------------------------------------------------------------
-- CONFERÊNCIA DO SCRIPT 2 (Preenchimento, nulos e faixas)
-- ----------------------------------------------------------------------------
SELECT
    COUNT(*) AS total_registros,
    COUNT(fa) AS com_fa,
    COUNT(*) - COUNT(fa) AS sem_fa,
    COUNT(fp) AS com_fp,
    COUNT(*) - COUNT(fp) AS sem_fp,
    COUNT(fng) AS com_fng,
    COUNT(*) - COUNT(fng) AS sem_fng,
    COUNT(fns) AS com_fns,
    COUNT(*) - COUNT(fns) AS sem_fns,
    COUNT(fnwc) AS com_fnwc,
    COUNT(*) - COUNT(fnwc) AS sem_fnwc
FROM MAM.ouro.avm_apto_lote6;

-- Conferência auxiliar: faixas de valores calculados
SELECT
    ROUND(MIN(fa)::numeric, 4) AS min_fa,
    ROUND(MAX(fa)::numeric, 4) AS max_fa,
    ROUND(MIN(fp)::numeric, 4) AS min_fp,
    ROUND(MAX(fp)::numeric, 4) AS max_fp,
    ROUND(MIN(fng)::numeric, 4) AS min_fng,
    ROUND(MAX(fng)::numeric, 4) AS max_fng,
    ROUND(MIN(fns)::numeric, 4) AS min_fns,
    ROUND(MAX(fns)::numeric, 4) AS max_fns,
    ROUND(MIN(fnwc)::numeric, 4) AS min_fnwc,
    ROUND(MAX(fnwc)::numeric, 4) AS max_fnwc
FROM MAM.ouro.avm_apto_lote6;

-- Conferência auxiliar: valores de padrão que ficaram como NULL (sem match)
SELECT
    COALESCE(NULLIF(TRIM(padrao_imovel), ''), '(vazio/nulo)') AS padrao_original,
    COUNT(*) AS qtd_registros
FROM MAM.ouro.avm_apto_lote6
WHERE fp IS NULL
GROUP BY 1
ORDER BY qtd_registros DESC;