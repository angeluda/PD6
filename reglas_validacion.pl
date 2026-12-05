% Modulo para JSON
:- use_module(library(json)).

% Cargar catalogos una sola vez al inicio
:- ensure_loaded('kb_inec.pl').
:- ensure_loaded('kb_wikidata.pl').

:- encoding(utf8).

:- set_prolog_flag(encoding, utf8).

% Cargar los alias
:- ensure_loaded('aprendizaje.pl').

% Normalizar mayusculas
normalizar(Texto, Norm) :-
    (   var(Texto)
    ->  Norm = Texto
    ;   format(atom(TextoAtom), '~w', [Texto]),
        normalize_space(atom(Limpio), TextoAtom),
        downcase_atom(Limpio, Norm)
    ).

% Verificar para provincias de cada catalogo
verificar_catalogo(ValorNorm, 'provincia') :-
    normalizar(ValorNorm, Valor),
    provincia(_, Valor).

verificar_catalogo(ValorNorm, 'provincia') :-
    normalizar(ValorNorm, Valor),
    wikidata_provincia(_, Valor, _, _).

% Verificar para los cantones de cada catalogo
verificar_catalogo(ValorNorm, 'canton') :-
    normalizar(ValorNorm, Valor),
    canton(_, Valor, _).

verificar_catalogo(ValorNorm, 'canton') :-
    normalizar(ValorNorm, Valor),
    wikidata_canton(_, Valor, _, _).

% Verificar para las parroquias de cada catalogo
verificar_catalogo(ValorNorm, 'parroquia') :-
    normalizar(ValorNorm, Valor),
    parroquia(_, Valor, _).

verificar_catalogo(ValorNorm, 'parroquia') :-
    normalizar(ValorNorm, Valor),
    wikidata_canton(_, _, _, Valor).

% Verificacion en catalogo oficial o si es alias aprendido
verificar(ValorNorm, Tipo) :-
    verificar_catalogo(ValorNorm, Tipo), !.

verificar(ValorNorm, Tipo) :-
    es_alias_valido(ValorNorm, Tipo).

% Caso base se recorrio todas las filas y se guardo
validar_lista([], _, []) :- !.

% Un valor es valido
validar_lista([X|Xs], Tipo, [X|Ws]):-
    verificar(X, Tipo), !,
    validar_lista(Xs, Tipo, Ws).

% Un valor no es valido
validar_lista([_|Xs], Tipo, Ws):-
    validar_lista(Xs, Tipo, Ws).

% Relacion parroquia-canton
pertenece_directo(ParroquiaNorm, CantonNorm):-
    normalizar(ParroquiaNorm, Parroquia),
    normalizar(CantonNorm, Canton),
    parroquia(_, Parroquia, CodCant),
    canton(CodCant, Canton, _).

% Relacion canton-provincia
pertenece_directo(CantonNorm, ProvNorm):-
    normalizar(CantonNorm, Canton),
    normalizar(ProvNorm, Prov),
    canton(_, Canton, CodProv),
    provincia(CodProv, Prov).

% Caso base relacion directa
pertenece_camino(Hijo, Padre, _) :-
    pertenece_directo(Hijo, Padre), !.

% Caso recursivo solo avanza si intermedio no fue visitado
pertenece_camino(Hijo, Padre, Visitados) :-
    pertenece_directo(Hijo, Intermedio),
    \+ member(Intermedio, Visitados),
    pertenece_camino(Intermedio, Padre, [Intermedio | Visitados]), !.

% Guardar el recorrido inicial en Visitados
pertenece_a(HijoNorm, PadreNorm) :-
    normalizar(HijoNorm, Hijo),
    normalizar(PadreNorm, Padre),
    Hijo \= '',
    Padre \= '',
    pertenece_camino(Hijo, Padre, [Hijo]).

% Conexion entre catalogos
enlazar_provincia(ProvNorm, CodINEC, QId, Iso):-
    normalizar(ProvNorm, Prov),
    provincia(CodINEC, Prov),
    wikidata_provincia(QId, Prov, _, Iso).

enlazar_canton(CantonNorm, ProvNorm, CodINEC, QId) :-
    normalizar(CantonNorm, Canton),
    normalizar(ProvNorm, Prov),
    canton(CodINEC, Canton, CodProv),
    provincia(CodProv, Prov),
    wikidata_provincia(QIdProv, Prov, _, _),
    wikidata_canton(QId, Canton, QIdProv, _).

% Valores no validos
valor_erroneo(Valor, Tipo) :-
    \+ verificar(Valor, Tipo).

% Aprobar los valores no validos si son mayor al '80%'
evaluar_columna(Valores, TipoPropuesto, Estado, Porcentaje, Invalidos) :-
    length(Valores, Total),
    Total > 0,
    validar_lista(Valores, TipoPropuesto, Validos),
    length(Validos, NumValidos),
    findall(V, (member(V, Valores), valor_erroneo(V, TipoPropuesto)), Invalidos),
    Porcentaje is (NumValidos * 100.0) / Total,
    Porcentaje >= 80.0,
    Estado = 'aprobada'.

% No aprobar los valores no validos si son mayor al '80%'
evaluar_columna(Valores, TipoPropuesto, Estado, Porcentaje, Invalidos) :-
    length(Valores, Total),
    Total > 0,
    validar_lista(Valores, TipoPropuesto, Validos),
    length(Validos, NumValidos),
    findall(V, (member(V, Valores), valor_erroneo(V, TipoPropuesto)), Invalidos),
    Porcentaje is (NumValidos * 100.0) / Total,
    Porcentaje < 80.0,
    Estado = 'no aprobada'.

% Puente para recibir datos y enviar datos a Python
ejecutar_desde_json(ArchivoEntrada, ArchivoSalida) :-
    open(ArchivoEntrada, read, In, [encoding(utf8)]),
    json_read_dict(In, Peticion),
    close(In),
    procesar_peticion(Peticion, Respuesta),
    open(ArchivoSalida, write, Out, [encoding(utf8)]),
    json_write_dict(Out, Respuesta),
    close(Out).

% Evaluar columnas propuestas por la IA
procesar_peticion(_{accion: "evaluar", columnas: Cols}, _{resultados: Res}) :-
    maplist(evaluar_dict_columna, Cols, Res).

% Validar jerarquia fila por fila parroquia - canton - provincia
procesar_peticion(_{accion: "jerarquia", filas: Filas}, _{errores_jerarquia: Errores}) :-
    findall(
        ErrorDict,
        (   member(F, Filas),
            get_dict(fila, F, NumFila),
            get_dict(provincia, F, ProvRaw),
            get_dict(canton, F, CantRaw),
            get_dict(parroquia, F, ParrRaw),
            resolver_alias(ProvRaw, provincia, ProvOfi),
            resolver_alias(CantRaw, canton, CantOfi),
            (   CantRaw \= "", ProvRaw \= "", \+ pertenece_a(CantOfi, ProvOfi)
            ->  Motivo = "El cantón no pertenece a la provincia"
            ;   ParrRaw \= "", CantRaw \= "",
                resolver_alias(ParrRaw, parroquia, ParrOfi),
                \+ pertenece_a(ParrOfi, CantOfi)
            ->  Motivo = "La parroquia no pertenece al cantón"
            ;   ParrRaw \= "", CantRaw == "", ProvRaw \= "",
                resolver_alias(ParrRaw, parroquia, ParrOfi),
                \+ pertenece_a(ParrOfi, ProvOfi)
            ->  Motivo = "La parroquia no pertenece a la provincia (transitiva)"
            ),
            ErrorDict = _{
                fila: NumFila,
                provincia: ProvRaw,
                canton: CantRaw,
                parroquia: ParrRaw,
                motivo: Motivo
            }
        ),
        Errores
    ).

% Guardar un nuevo alias aprendido con persistencia
procesar_peticion(_{accion: "aprender", variante: Var, oficial: Ofi, tipo: TipoStr}, Resp) :-
    atom_string(Tipo, TipoStr),
    (   aprender_alias(Var, Ofi, Tipo)
    ->  Resp = _{estado: "guardado"}
    ;   Resp = _{estado: "error_oficial"}
    ).

% Guarda los resultados de la peticion
evaluar_dict_columna(Col, _{
    columna: Col.nombre,
    propuesta: Col.tipo,
    estado: Estado,
    porcentaje: Porc,
    invalidos: Invalidos
}) :-
    atom_string(TipoAtom, Col.tipo),
    evaluar_columna(Col.valores, TipoAtom, Estado, Porc, Invalidos).
