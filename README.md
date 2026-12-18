# Pipeline SQL de Produção — Cálculo de VU_i, VR e Estatísticas (Apartamentos / MAM)

Conjunto modular de scripts SQL para PostgreSQL destinado ao processamento de anúncios de apartamentos em lotes de entrega no ambiente `MAM`, calculando fatores de homogeneização, valor unitário ajustado ($VU_i$), valor de referência ($VR$) e métricas estatísticas por anúncio e por conurbação.

## Estrutura do Repositório

```text
scripts_calculo_vui_prod/
├── criar_tabela.sql
├── calcular_fatores.sql
├── calcular_vui_e_vr_anuncio.sql
├── calcular_estatisticas.sql
└── README.md
```

## Visão Geral do Fluxo (Ordem de Execução)

1. **`criar_tabela.sql`** — Materializa a tabela de trabalho/resultado do lote via `LEFT JOIN` entre a camada Prata e a camada Ouro, já filtrando o tipo de imóvel e o lote de entrega.
2. **`calcular_fatores.sql`** — Calcula os fatores multiplicativos (`fa`, `fp`, `fng`, `fns`, `fnwc`) sem preenchimento automático de fallback.
3. **`calcular_vui_e_vr_anuncio.sql`** — Calcula `vu_i` e `vr_anuncio` apenas quando todas as entradas e fatores necessários estão presentes.
4. **`calcular_estatisticas.sql`** — Calcula e grava as estatísticas por anúncio e por conurbação (`na_anuncio`, `na_mediano`, `desvio_absoluto`, `da_medio`, `cod`, `dp_amostral`, `ndp`, `qtd_discrepantes_conurb` e `discrepante`).

---

## Detalhamento de Cada Script

### 1. `criar_tabela.sql`
- **Objetivo:** Criar (ou recriar) a tabela de destino do lote com as colunas de identificação, variáveis de entrada, `vu_apartamento` e colunas reservadas (`NULL`) para as próximas etapas.
- **Regras aplicadas:**
  - `LEFT JOIN` entre `MAM.prata.dna_consolidada_lote{X}` e `MAM.ouro.vu_estimacao_ml_lote{X}` por `cd_setor` normalizado (`TRIM(CAST(... AS TEXT))`).
  - Filtro de escopo: `tipo_imovel_agrupado = 'apartamento'` e `lote_entrega = 'lote_{X}'` (sem manter essas duas colunas de filtro na tabela de saída).
  - Filtro básico de integridade: `area > 0` e `valor > 0` (não nulos).
- **Saída/Conferência:** Contagem total de registros e cobertura de `cd_setor`, `cod_mun_conurbado` e `vu_apartamento`.

### 2. `calcular_fatores.sql`
- **Objetivo:** Atualizar os fatores do modelo multiplicativo na tabela do lote:
  - `fa`: `POWER(area / 100.0, -0.12)`
  - `fp`: mapeamento de `padrao_imovel` (`baixo` -> `0.65`, `médio`/`medio` -> `1.00`, `alto` -> `1.54`)
  - `fng`: `POWER(1.03, num_vagas_garagem - 2)`
  - `fns`: `POWER(1.04, num_suites - 1)`
  - `fnwc`: `POWER(1.01, num_banheiros - 2)`
- **Comportamento frente a nulos:** Sem `COALESCE` nem `ELSE 1.00`; valores ausentes ou não mapeados permanecem `NULL`.
- **Saída/Conferência:** Contagem de preenchidos/nulos, faixas (`MIN`/`MAX`) de cada fator e listagem de valores de `padrao_imovel` que ficaram sem correspondência.

### 3. `calcular_vui_e_vr_anuncio.sql`
- **Objetivo:** Calcular `vu_i = vu_apartamento * fa * fp * fng * fns * fnwc` e `vr_anuncio = vu_i * area`.
- **Comportamento frente a nulos:** Exige que `vu_apartamento`, todos os 5 fatores e `area > 0` estejam preenchidos; caso contrário, mantém `NULL` (evitando propagação silenciosa).
- **Saída/Conferência:** Cobertura de `vu_i` e `vr_anuncio`, faixas de valores e diagnóstico da variável faltante nos registros nulos.

### 4. `calcular_estatisticas.sql`
- **Objetivo:** Calcular métricas por anúncio e por conurbação (`cod_mun_conurbado`) e gravá-las na tabela do lote:
  - Por anúncio: `na_anuncio` (`vr_anuncio / preco_anuncio`), `desvio_absoluto` (`|na_anuncio - na_mediano|`), `ndp` (`(preco_anuncio - vr_anuncio) / dp_amostral`) e `discrepante` (`|ndp| >= 2.5`).
  - Por conurbação: `contagem_anuncios_conurb`, `na_mediano` (`PERCENTILE_CONT(0.5)`), `da_medio` (média dos desvios absolutos), `cod` (`da_medio / na_mediano`), `dp_amostral` e `qtd_discrepantes_conurb`.
- **Atualização:** Utiliza `ctid` no `UPDATE ... FROM` para associar cada linha calculada ao seu registro no PostgreSQL.
- **Saída/Conferência:** Resumo geral de cobertura/discrepantes e tabela agregada por conurbação.

---

## Pontos de Subjetividade e Premissas a Auditar

Embora o pipeline evite imputação silenciosa via `COALESCE`, existem escolhas metodológicas e operacionais que devem ser validadas com a coordenação/documentação do projeto:

1. **Parâmetros e pesos do modelo multiplicativo (`calcular_fatores.sql`):** Os expoentes/coeficientes (`-0.12`, `0.65` / `1.00` / `1.54`, `1.03`, `1.04`, `1.01`) e os centros de referência (`100 m²`, `2` vagas, `1` suíte, `2` banheiros) representam uma calibração específica; alterações metodológicas exigem revisão formal antes de reprocessar lotes.
2. **Normalização textual de `padrao_imovel`:** O mapeamento usa `LOWER(TRIM(...))` e compara literais esperados (`baixo`, `médio`/`medio`, `alto`). Variações de nomenclatura (ex.: `"médio alto"`, `"alto padrão"`) viram `NULL` e dependem de auditoria manual na consulta de conferência.
3. **Critério de discrepância (`|NDP| >= 2.5`):** O limiar de `2.5` é uma convenção estatística adotada para sinalização de outliers, não uma verdade absoluta de mercado.
4. **Cálculo de `dp_amostral` sobre resíduos `preco_anuncio - vr_anuncio`:** Em conurbações pequenas (`COUNT <= 1`) ou com variância nula, `dp_amostral` fica `NULL` e `discrepante` não é classificado (`NULL`), o que deve ser considerado na leitura de lotes com baixa amostragem.
5. **Granularidade de saída:** Replicar métricas da conurbação em cada linha facilita filtros e exportações avulsas, mas aumenta redundância de armazenamento em comparação a uma tabela resumo separada.
6. **Uso de `ctid` no `UPDATE`:** Funciona bem para atualizações pontuais no PostgreSQL, mas não substitui uma chave primária/identificador único em rotinas que exijam reprocessamento incremental ou concorrência.

---

## Variáveis e Parâmetros para Trocar a Cada Lote

Ao rodar o pipeline para um novo lote (por exemplo, saindo de `lote_6` para `lote_7`), revise e substitua:

| Local / Script | Variável ou trecho | Exemplo atual (Lote 6) | O que ajustar |
| :--- | :--- | :--- | :--- |
| `criar_tabela.sql` | Tabela de destino | `MAM.ouro.avm_apto_lote6` | Atualizar o sufixo do lote (e schema, se aplicável) |
| `criar_tabela.sql` | Tabela Prata (`FROM`) | `MAM.prata.dna_consolidada_lote6` | Apontar para a tabela Prata correspondente ao lote |
| `criar_tabela.sql` | Tabela Ouro (`LEFT JOIN`) | `MAM.ouro.vu_estimacao_ml_lote6` | Apontar para a tabela Ouro correspondente ao lote |
| `criar_tabela.sql` | Filtro `lote_entrega` | `'lote_6'` | Trocar para o identificador do lote alvo (ex.: `'lote_7'`) |
| `calcular_fatores.sql` | Tabela alvo (`UPDATE` / `SELECT`) | `MAM.ouro.avm_apto_lote6` | Mesma tabela de destino criada no Script 1 |
| `calcular_vui_e_vr_anuncio.sql` | Tabela alvo (`UPDATE` / `SELECT`) | `MAM.ouro.avm_apto_lote6` | Mesma tabela de destino criada no Script 1 |
| `calcular_estatisticas.sql` | Tabela alvo (`FROM` / `UPDATE`) | `MAM.ouro.avm_apto_lote6` | Mesma tabela de destino criada no Script 1 |

> **Dica de execução:** Sempre execute os scripts na ordem (`1 -> 2 -> 3 -> 4`) dentro da mesma transação (ou validando as consultas de conferência de cada etapa) e confirme que o editor SQL está configurado para dialeto PostgreSQL (evitando falsos alertas de sintaxe de outros motores)[cite: 4].