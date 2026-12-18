-- ============================================================================
-- SCRIPT 1 (PRODUÇÃO): Cria tabela nova com filtros + JOIN Prata e Ouro
-- ============================================================================

DROP TABLE IF EXISTS MAM.ouro.avm_apto_lote6;

CREATE TABLE MAM.ouro.avm_apto_lote6 AS
SELECT
    -- 1. Identificação e agrupamento
    p.id_fonte,
    p.estado_sigla,
    p.cod_mun,
    p.cd_setor,
    p.cod_mun_conurbado,
    p.capital_conurbado,

    -- 2. Variáveis de entrada (Prata) usadas nos cálculos e validações
    p.area,
    p.valor AS preco_anuncio,
    p.padrao_imovel,
    p.num_vagas_garagem,
    p.num_suites,
    p.num_banheiros,

    -- 3. Valor unitário base do setor (Ouro)
    o.vu_apartamento,

    -- 4. Colunas reservadas para o Script 2 (Fatores)
    CAST(NULL AS DOUBLE PRECISION) AS fa,
    CAST(NULL AS DOUBLE PRECISION) AS fp,
    CAST(NULL AS DOUBLE PRECISION) AS fng,
    CAST(NULL AS DOUBLE PRECISION) AS fns,
    CAST(NULL AS DOUBLE PRECISION) AS fnwc,

    -- 5. Colunas reservadas para o Script 3 (VU_i e VR)
    CAST(NULL AS DOUBLE PRECISION) AS vu_i,
    CAST(NULL AS DOUBLE PRECISION) AS vr_anuncio,

    -- 6. Colunas reservadas para o Script 4 (Estatísticas por anúncio e por conurbação)
    CAST(NULL AS DOUBLE PRECISION) AS na_anuncio,
    CAST(NULL AS DOUBLE PRECISION) AS desvio_absoluto,
    CAST(NULL AS DOUBLE PRECISION) AS ndp,
    CAST(NULL AS BOOLEAN)          AS discrepante,
    CAST(NULL AS DOUBLE PRECISION) AS na_mediano,
    CAST(NULL AS DOUBLE PRECISION) AS da_medio,
    CAST(NULL AS DOUBLE PRECISION) AS cod,
    CAST(NULL AS DOUBLE PRECISION) AS dp_amostral,
    CAST(NULL AS BIGINT)           AS contagem_anuncios_conurb,
    CAST(NULL AS BIGINT)           AS qtd_discrepantes_conurb

FROM MAM.prata.dna_consolidada_lote6 AS p
LEFT JOIN MAM.ouro.vu_estimacao_ml_lote6 AS o
    ON TRIM(CAST(p.cd_setor AS TEXT)) = TRIM(CAST(o.cd_setor AS TEXT))
WHERE LOWER(TRIM(p.tipo_imovel_agrupado)) = 'apartamento'
  AND LOWER(TRIM(p.lote_entrega)) = 'lote_6'
  AND p.area IS NOT NULL
  AND p.area > 0
  AND p.valor IS NOT NULL
  AND p.valor > 0;

-- ----------------------------------------------------------------------------
-- CONFERÊNCIA DO SCRIPT 1
-- ----------------------------------------------------------------------------
SELECT
    COUNT(*) AS total_registros,
    COUNT(cd_setor) AS com_cd_setor,
    COUNT(cod_mun_conurbado) AS com_conurbacao,
    COUNT(vu_apartamento) AS com_vu_apartamento,
    COUNT(*) - COUNT(vu_apartamento) AS sem_vu_apartamento
FROM MAM.ouro.avm_apto_lote6;