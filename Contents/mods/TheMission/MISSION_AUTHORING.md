# The Mission: Mission Authoring Pattern

## Editor dentro do jogo (B42.21)

Nao e mais necessario editar Lua para criar as missoes suportadas pelo mod.

- Em Multiplayer, entre com uma conta `admin`, clique com o botao direito no
  mundo e abra `TheMission Config`.
- Em Single Player, inicie o jogo com Debug ativo e use a mesma opcao no menu
  de contexto.
- A lista mostra todas as missoes atualmente registradas, inclusive as que
  acompanham o mod. `Editar` cria uma sobrescrita persistente; `Excluir`
  desativa qualquer missao naquele save sem alterar os arquivos originais.
- `Nova missao` cria um ID seguro no servidor. O snapshot confirmado e aplicado
  imediatamente em SP e transmitido para todos os clientes MP, sem reset.
- `Visibilidade` define quem pode encontrar e aceitar a missao: `Todos os jogadores`
  ou `Somente admins (teste)`. Salve como somente admins para testar e depois edite
  para todos. A permissao tambem e conferida pelo servidor ao aceitar.
- Missoes antigas continuam publicas. Se uma missao publica for alterada para
  somente admins, quem ja a aceitou conserva o progresso e pode termina-la pela
  lista de missoes ativas; ela deixa de aparecer na lista de novas missoes.
- Recompensas fixas usam `Base.Item xQuantidade`. Pools usam
  `pool:nome_do_pool xQuantidade`. Separe recompensas com `;`.

O catalogo fica salvo pelo sistema oficial `GlobalModData`, na tabela
`TM42_AdminMissionCatalog`. A restauracao ocorre em `OnInitGlobalModData`,
depois que `global_mod_data.bin` e carregado pelo jogo. As definicoes originais
em Lua nao sao apagadas, portanto continuam disponiveis em outros saves.

`42/media/lua/shared/TM42_Missions_Custom.lua` continua sendo o catalogo custom
que acompanha o mod. O editor nao torna esse arquivo obsoleto: ele guarda apenas
as adicoes, edicoes e exclusoes daquele save. Nao remova o arquivo se quiser
manter as missoes custom incluidas em novos mundos.

As missoes padrao agora sao tabelas Lua legiveis. A conversao preservou os 20 IDs,
metas, recompensas, chaves de traducao e prerequisitos do pacote anterior.

## Estrutura do catalogo

O registro final e montado em tres camadas, nesta ordem:

1. `TM42_Missions_Default.lua`: pacote base legivel.
2. `TM42_Missions_Custom.lua`: conteudo custom distribuido com o mod.
3. `TM42_AdminMissionCatalog`: sobrescritas persistentes criadas pela UI.

A camada posterior sobrescreve a anterior quando usa o mesmo ID. Uma exclusao
pela UI grava o ID na lista `disabled` do save; ela nao apaga arquivos do mod.

Arquivos principais:

- `TM42_Config.lua`: monta categorias, tipos e o registro final de missoes.
- `TM42_MissionCatalog.lua`: valida, copia e persiste somente dados simples.
- `TM42_Server.lua`: autoridade MP para salvar/excluir e transmitir o snapshot.
- `TM42_Logic.lua`: recebe o snapshot e atualiza o registro/UI do cliente.
- `TM42_AdminUI.lua`: lista e editor administrativo redimensionavel.
- `TM42_MissionItems.lua`: consumo dos itens exigidos, compartilhado entre SP e MP.

Nao existe polling para o editor. A sincronizacao ocorre ao abrir a janela e
depois de uma alteracao confirmada pelo servidor. As duas janelas usam o resize
nativo de `ISCollapsableWindow`, ancoras e limite de viewport; nenhum filho ou
evento novo e criado durante o arraste.

O catalogo usa agora o formato 3. Dados anteriores sao lidos automaticamente;
`adminOnly` ausente equivale a `false`. O ID do mod e as chaves de persistencia
existentes continuam os mesmos. Nao e necessario apagar dados ou recomecar o save.
Para uma missao escrita em Lua, use `adminOnly = true` na tabela ou nos helpers.

## Mission Helpers

```lua
local A = TM42.MissionAuthoring
local R = {
    item = A.rewardItem,
    pool = A.rewardPool
}
```

## Mission Types

```lua
A.kill({
    id = "custom_kill_example",
    letter = "J",
    title = "Example Kill Mission",
    description = "Kill 100 zombies.",
    kills = 100,
    sortOrder = 2100,
    rewards = { R.pool("tool", 1) }
})

A.walk({
    id = "custom_walk_example",
    letter = "W",
    title = "Example Walk Mission",
    description = "Walk 1 km.",
    meters = 1000,
    sortOrder = 2200,
    rewards = { R.item("Base.Bag_Schoolbag", 1) }
})

A.gather({
    id = "custom_gather_example",
    letter = "C",
    title = "Example Gather Mission",
    description = "Carry 10 planks.",
    item = "Base.Plank",
    count = 10,
    sortOrder = 2300,
    rewards = { R.pool("magazine", 1) }
})

A.survive({
    id = "custom_survive_example",
    letter = "S",
    title = "Example Survive Mission",
    description = "Survive 7 days.",
    days = 7,
    sortOrder = 2400,
    rewards = { R.pool("book", 1) }
})

A.refill({
    id = "custom_refill_example",
    letter = "R",
    title = "Example Refill Mission",
    description = "Kill 350 zombies and walk 2 km.",
    kills = 350,
    meters = 2000,
    sortOrder = 2500,
    rewards = { R.pool("xp_refill_clean_plus", 1) }
})
```

## Chains

Use `A.chain` when missions must be completed in sequence:

```lua
local missions = A.chain({
    A.kill({ id = "step_1", kills = 10, rewards = { R.pool("tool", 1) } }),
    A.kill({ id = "step_2", kills = 25, rewards = { R.pool("book", 1) } })
})
```

`step_2` will automatically require `step_1`.

## Discovery trails

In the mission editor, create a trail and choose **Discovery** as its type.
In Lua definitions, give its missions the same `sequenceID` and set
`trailKind = "discovery"`. Use a stable sequence ID and stable mission IDs.

The trail appears after the first quest in it is discovered. Other quests in
that trail appear as `???` in its list, and discovery is required before the
player can accept them. Existing quest prerequisites still apply. The header
counts discovered trails after **Ready to claim**.

For a mod that loads after `TheMission42`, use the server-side API after its
own discovery condition succeeds:

```lua
require "TM42_API"

if isServer() and TM42.API.isCompatible(3) then
    local ok, changedOrReason = TM42.API.unlockMission(player, "your_quest_id")
end
```

The API takes the connected player and a mission ID. It returns
`true, true` when it unlocks the quest or its trail, `true, false` when both
were already discovered, or `false, reason` on rejection. TheMission stores
discovery in its multiplayer player history and sends the updated state to
that player's quest UI.

## Reward Pools

Reward pools live in `42/media/lua/shared/TM42_MissionRewards.lua`.
Use pools for random rewards and `R.item` for fixed rewards.
