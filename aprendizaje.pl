:- encoding(utf8).

:- set_prolog_flag(encoding, utf8).

:- use_module(library(persistency)).

% Persistencia mas alla de la memoria
:- persistent
    alias_aprendido(variante:atom, valor_oficial:atom, tipo:atom).

:- dynamic memoria_iniciada/0.

% Normalizacion
normalizar_alias(Texto, Norm) :-
    format(atom(TextoAtom), '~w', [Texto]),
    normalize_space(atom(Limpio), TextoAtom),
    downcase_atom(Limpio, Norm).

% Si ya esta la memoria cargarda entonces no cargarmos otra vez
iniciar_memoria :-
    memoria_iniciada, !.

% Iniciar la base de datos donde se guarda los alias
iniciar_memoria :-
    db_attach('db_alias.pl', []),
    asserta(memoria_iniciada).

% Guardar nuevos alias si el usuario confirma
aprender_alias(VarianteNorm, OficialNorm, Tipo) :-
    iniciar_memoria,
    normalizar_alias(VarianteNorm, Variante),
    normalizar_alias(OficialNorm, Oficial),
    (   alias_aprendido(Variante, Oficial, Tipo)
    ->  true
    ;   assert_alias_aprendido(Variante, Oficial, Tipo)
    ).

% Consulta de alias ya aprendidos
es_alias_valido(ValorNorm, Tipo) :-
    iniciar_memoria,
    normalizar_alias(ValorNorm, Valor),
    alias_aprendido(Valor, Oficial, Tipo),
    verificar(Oficial, Tipo).

% Si existe un alias aprendido, devuelve el nombre oficial, si no, el
% texto normalizado
resolver_alias(TextoRaw, Tipo, Oficial) :-
    iniciar_memoria,
    normalizar_alias(TextoRaw, Norm),
    (   alias_aprendido(Norm, Oficial, Tipo)
    ->  true
    ;   Oficial = Norm
    ).

