-- ============================================================================
-- SCRIPT 4 (PRODUÇÃO): Calcula e grava estatísticas (NA, DA, COD, DP, NDP)
-- ============================================================================

WITH base AS (
    SELECT
        ctid AS linha_id,
        cod_mun_conurbado,
        preco_anuncio,
        vr_anuncio,
        vr_anuncio / NULLIF(preco_anuncio, 0) AS na_anuncio,
        preco_anuncio - vr_anuncio AS diff_preco_vr
    FROM MAM.ouro.avm_apto_lote6
    WHERE vu_i IS NOT NULL
      AND vr_anuncio IS NOT NULL
      AND preco_anuncio IS NOT NULL
      AND preco_anuncio > 0
      AND cod_mun_conurbado IS NOT NULL
),
agregado_conurbacao AS (
    SELECT
        cod_mun_conurbado,
        COUNT(*) AS contagem_anuncios_conurb,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY na_anuncio) AS na_mediano,
        CASE
            WHEN COUNT(*) > 1
            THEN SQRT(SUM(POWER(diff_preco_vr, 2)) / (COUNT(*) - 1))
            ELSE NULL
        END AS dp_amostral
    FROM base
    GROUP BY cod_mun_conurbado
),
com_desvio AS (
    SELECT
        b.linha_id,
        b.cod_mun_conurbado,
        b.na_anuncio,
        b.diff_preco_vr,
        a.contagem_anuncios_conurb,
        a.na_mediano,
        a.dp_amostral,
        ABS(b.na_anuncio - a.na_mediano) AS desvio_absoluto
    FROM base b
    INNER JOIN agregado_conurbacao a
        ON b.cod_mun_conurbado = a.cod_mun_conurbado
),
metricas_conurbacao AS (
    SELECT
        cod_mun_conurbado,
        MAX(contagem_anuncios_conurb) AS contagem_anuncios_conurb,
        MAX(na_mediano) AS na_mediano,
        AVG(desvio_absoluto) AS da_medio,
        AVG(desvio_absoluto) / NULLIF(MAX(na_mediano), 0) AS cod,
        MAX(dp_amostral) AS dp_amostral,
        COUNT(*) FILTER (
            WHERE ABS(diff_preco_vr / NULLIF(dp_amostral, 0)) >= 2.5
        ) AS qtd_discrepantes_conurb
    FROM com_desvio
    GROUP BY cod_mun_conurbado
),
calculado_por_linha AS (
    SELECT
        c.linha_id,
        c.na_anuncio,
        c.desvio_absoluto,
        c.diff_preco_vr / NULLIF(m.dp_amostral, 0) AS ndp,
        CASE
            WHEN m.dp_amostral IS NULL OR m.dp_amostral = 0 THEN NULL
            WHEN ABS(c.diff_preco_vr / m.dp_amostral) >= 2.5 THEN TRUE
            ELSE FALSE
        END AS discrepante,
        m.na_mediano,
        m.da_medio,
        m.cod,
        m.dp_amostral,
        m.contagem_anuncios_conurb,
        m.qtd_discrepantes_conurb
    FROM com_desvio c
    INNER JOIN metricas_conurbacao m
        ON c.cod_mun_conurbado = m.cod_mun_conurbado
)
UPDATE MAM.ouro.avm_apto_lote6 AS t
SET
    na_anuncio               = calc.na_anuncio,
    desvio_absoluto          = calc.desvio_absoluto,
    ndp                      = calc.ndp,
    discrepante              = calc.discrepante,
    na_mediano               = calc.na_mediano,
    da_medio                 = calc.da_medio,
    cod                      = calc.cod,
    dp_amostral              = calc.dp_amostral,
    contagem_anuncios_conurb = calc.contagem_anuncios_conurb,
    qtd_discrepantes_conurb  = calc.qtd_discrepantes_conurb
FROM calculado_por_linha AS calc
WHERE t.ctid = calc.linha_id;

-- ----------------------------------------------------------------------------
-- CONFERÊNCIA 1: Cobertura geral das estatísticas na tabela
-- ----------------------------------------------------------------------------
SELECT
    COUNT(*) AS total_registros,
    COUNT(na_anuncio) AS com_na_anuncio,
    COUNT(cod) AS com_cod,
    COUNT(ndp) AS com_ndp,
    COUNT(*) FILTER (WHERE discrepante IS TRUE) AS total_discrepantes,
    COUNT(*) FILTER (WHERE discrepante IS FALSE) AS total_nao_discrepantes,
    COUNT(*) FILTER (WHERE discrepante IS NULL) AS sem_classificacao_ndp
FROM MAM.ouro.avm_apto_lote6;

-- ----------------------------------------------------------------------------
-- CONFERÊNCIA 2: Resumo final por conurbação (pronto para auditoria/export)
-- ----------------------------------------------------------------------------
SELECT
    cod_mun_conurbado,
    MAX(capital_conurbado) AS capital_conurbado,
    MAX(contagem_anuncios_conurb) AS contagem_anuncios,
    ROUND(MAX(na_mediano)::numeric, 4) AS na_mediano,
    ROUND(MAX(da_medio)::numeric, 4) AS da_medio,
    ROUND(MAX(cod)::numeric, 4) AS cod,
    ROUND(MAX(dp_amostral)::numeric, 2) AS dp_amostral,
    MAX(qtd_discrepantes_conurb) AS qtd_discrepantes
FROM MAM.ouro.avm_apto_lote6
WHERE na_mediano IS NOT NULL
GROUP BY cod_mun_conurbado
ORDER BY cod_mun_conurbado;