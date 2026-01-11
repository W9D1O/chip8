program main;

uses
  sysUtils,raylib;

const
  maxReg = 16;
  horizontal = 64;
  vertical = 32;
  factor = 20;
  maxRAM = 4095;
  maxKey = 15;
  Emufont: array of byte = (
  $F0, $90, $90, $90, $F0, // 0
  $20, $60, $20, $20, $70, // 1
  $F0, $10, $F0, $80, $F0, // 2
  $F0, $10, $F0, $10, $F0, // 3
  $90, $90, $F0, $10, $10, // 4
  $F0, $80, $F0, $10, $F0, // 5
  $F0, $80, $F0, $90, $F0, // 6
  $F0, $10, $20, $40, $40, // 7
  $F0, $90, $F0, $90, $F0, // 8
  $F0, $90, $F0, $10, $F0, // 9
  $F0, $90, $F0, $90, $90, // A
  $E0, $90, $E0, $90, $E0, // B
  $F0, $80, $80, $80, $F0, // C
  $E0, $90, $90, $90, $E0, // D
  $F0, $80, $F0, $80, $F0, // E
  $F0, $80, $F0, $80, $80  // F
  );

type
  vReg = array[0..maxReg-1]of byte;
  TStack = array[0..maxReg-1]of word;
  TRam = array[0..maxRAM]of byte;
  TDisplay = array[0..vertical-1,0..horizontal-1] of byte;
  TKey = array[0..maxKey]of boolean;
  TFB = file of byte;
  TRegistros = record
    v:vReg;
    stack:TStack;
    st:byte;
    dt:byte;
    pc:word;
    sp:byte;
    i:word;
  end;
  TInstruction = record
    inst:word;
    nnn:word; // 12 bit direction 
    x:byte; // 4 bit number
    y:byte; // 4 bit number
    NN:byte; // 1 byte
    n:byte; //nibble
  end;

  Tchip8 = record
    reg:TRegistros;
    ram:TRam;
    stack:TStack;
    op:TInstruction;
    display:TDisplay;
    keys:TKey;
  end;

  TFuncion = procedure(var chip:Tchip8);
  TarrF = array[0..maxReg-1] of TFuncion;

procedure cargarFont(var ram:Tram);
var
  i:word;
begin
  for i:= 0 to length(EmuFont) - 1 do begin
    ram[i]:= EmuFont[i];
    //writeln('Esto es lo que tiene font: ',EmuFont[i]);
    //writeln('Esto es lo que tengo en ram: ',ram[i]);
  end;
  
end;

//Esto sieguro que se cambia si es que se agreagar una ventana para cargar ala aarom
procedure cargarRom(var f:TFB;pc:word;var ram:Tram);
var
  b:byte;
  index:word;
  rom:String;
begin
  writeln(ParamCount);
  if ParamCount > 0 then begin
    rom:= ParamStr(1);
    assign(f,rom);
    reset(f);
    index := pc;
    writeln('estoy en cargar rom y este es pc: ',pc);
    while(not eof(f))do begin
      read(f,b);
      ram[index]:= b;
      index:= index + 1;
    end;
    close(f);
  end;
end;



procedure initKey(var keys:TKey);
var
  i:byte;
begin
  for i:= 0 to maxKey do
    keys[i]:= false;
end;

procedure aumentarPC(var chip:Tchip8);
begin
  if(chip.reg.pc < 4094)then
    chip.reg.pc:= chip.reg.pc + 2;
end;

{Inst: 00E0}
{Esta instruccion tenia como proposito inicializar la matriz
que se usa como la pantalla, por alguna razona cuando la llamo genera un error.
 EInOutError es el error, no supe como solucionarlo
}
procedure initDisplay(var display:TDisplay);
var
  i,j:byte;
begin
  for i:= 0 to horizontal-1 do
    for j := 0 to vertical-1 do
      display[i][j]:= 0;
  end;

{Inst: 00EE}
procedure ret(var chip:Tchip8);
begin
  chip.reg.pc:= chip.stack[chip.reg.sp];
  chip.reg.sp:= chip.reg.sp - 1;
end;

procedure caseIns0(var chip:Tchip8);
begin
  if(chip.op.nn = $E0)then
    //initDisplay(chip.display)
  else if(chip.op.nn = $EE)then
    ret(chip);
end;

{Inst 1NNN}
procedure jump(var chip:Tchip8);
begin
  chip.reg.pc:= chip.op.nnn;
end;

{Inst 2nnn}
procedure callAddr(var chip:Tchip8);
begin
  chip.reg.sp:= chip.reg.sp + 1;
  chip.stack[chip.reg.sp]:= chip.reg.pc;
  jump(chip);
end;

{Inst 3xNN}
procedure seVxByte(var chip:Tchip8);
begin
  if(chip.reg.v[chip.op.x] = chip.op.nn)then
    aumentarPC(chip)
end;

{Inst 4xNN}
procedure sneVxByte(var chip:Tchip8);
begin
  if(chip.reg.v[chip.op.x] <> chip.op.nn)then
    aumentarPC(chip)
end;

{Inst 5xy0}
procedure seVxVy(var chip:Tchip8);
begin
  if(chip.reg.v[chip.op.x] = chip.reg.v[chip.op.y])then
    aumentarPC(chip);
end;

{Inst: 6xnn}
procedure loadVxByte(var chip : Tchip8);
begin
   chip.reg.v[chip.op.x]:= chip.op.nn;
end;

{Inst: 7xnn}
procedure addVxByte(var chip : Tchip8);
begin
   chip.reg.v[chip.op.x]:= chip.reg.v[chip.op.x] + chip.op.nn;
end;

{Inst: 8xy0}
procedure loadVxVy(var chip : Tchip8);
begin
   chip.reg.v[chip.op.x]:= chip.reg.v[chip.op.y];
end;

{Inst: 8xy1}
procedure orVxVy(var chip : Tchip8);
begin
   chip.reg.v[chip.op.x]:= chip.reg.v[chip.op.x] or chip.reg.v[chip.op.y];
end;

{Inst: 8xy2}
procedure andVxVy(var chip : Tchip8);
begin
   chip.reg.v[chip.op.x]:= chip.reg.v[chip.op.x] and chip.reg.v[chip.op.y];
end;

{Inst: 8xy3}
procedure xorVxVy(var chip : Tchip8);
begin
   chip.reg.v[chip.op.x]:= chip.reg.v[chip.op.x] xor chip.reg.v[chip.op.y];
end;

{Inst: 8xy4}
procedure addVxVy(var chip : Tchip8);
var
   num : word;
begin
   num:= chip.reg.v[chip.op.x] + chip.reg.v[chip.op.y];
   chip.reg.v[chip.op.x]:= num;
   if(num > $FF)then
      chip.reg.v[15]:= 1
   else
      chip.reg.v[15]:= 0;
end;

{Inst 8xyh5}
procedure subVxVy(var chip : Tchip8);
begin
   if(chip.reg.v[chip.op.x] >= chip.reg.v[chip.op.y])then
      chip.reg.v[15]:= 1
   else
      chip.reg.v[15]:= 0;
  chip.reg.v[chip.op.x]:= chip.reg.v[chip.op.x] - chip.reg.v[chip.op.y];
end;

{Inst: 8xy6}
procedure shrVx(var chip:Tchip8);
begin
  chip.reg.v[15]:= chip.reg.v[chip.op.x] and 1;
  chip.reg.v[chip.op.x]:= chip.reg.v[chip.op.x] shr 1;
end;


{Inst 8xy7}
procedure subnVxVy(var chip : Tchip8);
begin
   if(chip.reg.v[chip.op.y] >= chip.reg.v[chip.op.x])then
      chip.reg.v[15]:= 1
   else
      chip.reg.v[15]:= 0;
  chip.reg.v[chip.op.x]:= chip.reg.v[chip.op.y] - chip.reg.v[chip.op.x];
end;

{Inst: 8xyE}
procedure shlVx(var chip:Tchip8);
begin
  chip.reg.v[15]:= chip.reg.v[chip.op.x] shr 7;
  chip.reg.v[chip.op.x]:= chip.reg.v[chip.op.x] shl 1;
end;

procedure caseIns8(var chip:Tchip8);
begin
  case(chip.op.n) of
    0: loadVxVy(chip);
    1: orVxVy(chip);
    2: andVxVy(chip);
    3: xorVxVy(chip);
    4: addVxVy(chip);
    5: subVxVy(chip);
    6: shrVx(chip);
    7: subnVxVy(chip);
   14: shlVx(chip);
 end;
end;

{Inst: 9xy0}
procedure sneVxVy(var chip:Tchip8);
begin
  if(chip.reg.v[chip.op.x] <> chip.reg.v[chip.op.y])then
    aumentarPC(chip);
end;

{Inst: Annn}
procedure loadIaddr(var chip:Tchip8);
begin
  chip.reg.i:= chip.op.nnn;
end;

{Inst: Bnnn}
procedure jumpVaddr(var chip:Tchip8);
begin
  chip.reg.pc:= (chip.op.nnn + chip.reg.v[0]) mod (maxRAM + 1);
end;

{Inst: Cxnn}
procedure randomVxByte(var chip:Tchip8);
var
  b:byte;
begin
  b:= random(256);
  chip.reg.v[chip.op.x]:= chip.op.nn and b;
end;

{Inst: Dxyn}
procedure drawXYN(var chip:Tchip8);
var
 sprite,Spritebit,x,y,oldPixel:byte;
 i,j:integer;
begin

  chip.reg.v[15] := 0;

  for i := 0 to chip.op.n - 1 do begin
    sprite := chip.ram[chip.reg.i + i];
    y := (chip.reg.v[chip.op.y] + i) mod 32;

    for j := 0 to 7 do begin
      x := (chip.reg.v[chip.op.x] + j ) mod 64;

      spriteBit := (sprite shr (7 - j)) and 1;
      oldPixel := chip.display[y][x];

      if (spriteBit = 1) and (oldPixel = 1) then
        chip.reg.v[15] := 1;

      chip.display[y][x] := spriteBit xor oldPixel;
    end;
  end; 
end;

{Inst: Ex9E}
procedure skipVx(var chip:Tchip8);
begin
  if(chip.keys[chip.reg.v[chip.op.x]])then
    aumentarPC(chip);
end;


{Inst: ExA1}
procedure noskipVx(var chip:Tchip8);
begin
  if(not chip.keys[chip.reg.v[chip.op.x]])then
    aumentarPC(chip);
end;

procedure caseInsE(var chip:Tchip8);
begin
  if(chip.op.nn = $9E)then
    skipVx(chip)
  else if(chip.op.nn = $A1)then
    noskipVx(chip);
end;

{Inst: Fx07}
procedure loadVxDT(var v:vReg;x,dt:byte);
begin
  v[x]:= dt;
end;

{Inst: Fx0A}
procedure loadVxN(var keys:TKey;var v:vReg;x:byte;var pc:word);
var
  i:byte;
begin
  i:= 0;
  while(i < 16) and (not keys[i])do begin
    i:= i + 1;
  end;
  if(i < 16)then begin
    v[x]:= i;
    keys[i]:= false;
    end
  else
    pc:= pc - 2;
end;

{Inst: Fx15}
procedure loadDtVx(var v:vReg;x:byte;var dt:byte);
begin
  dt:= v[x];
end;

{Inst Fx18}
procedure loadSTVx(var st:byte; v:vReg;x:byte);
begin
  st:= v[x];
end;

{Inst Fx1E}
procedure addIVx(var ri:word;v:vReg;x:byte);
begin
  ri:= ri + v[x];
end;

{Inst Fx29}
procedure loadFontVx(var ri:word;vx:byte);
begin
  ri:= vx * 5;
end;

{Inst Fx33}
procedure loadBcdVx(ri:word;vx:byte;var ram:Tram);
var
  i:word;
begin
  for i:= 2 downto 0 do begin
    ram[ri + i]:= vx mod 10;
    vx:= vx div 10;
  end;
end;

{Inst Fx55}
procedure loadIVx(ri:word;v:vReg;x:byte;var ram:Tram);
var
  i:integer;
begin
  for i:= 0 to x do 
    ram[ri + i]:= v[i];
  //writeln('No implementado');
end;

{Inst Fx65}
procedure loadVxI(var v:vReg;x:byte;ri:word;ram:Tram);
var
  i:integer;
begin
  for i:= 0 to x do
    v[i]:= ram[i + ri];
  //writeln('No implementado');
end;



procedure caseInsF(var chip:Tchip8);
begin
  case(chip.op.nn)of
    $7: loadVxDT(chip.reg.v,chip.op.x,chip.reg.dt);
    $A: loadVxN(chip.keys,chip.reg.v,chip.op.x,chip.reg.pc);
   $15: loadDtVx(chip.reg.v,chip.op.x,chip.reg.dt);
   $18: loadSTVx(chip.reg.st,chip.reg.v,chip.op.x);
   $1E: addIVx(chip.reg.i,chip.reg.v,chip.op.x);
   $29: loadFontVx(chip.reg.i,chip.reg.v[chip.op.x]);
   $33: loadBcdVx(chip.reg.i,chip.reg.v[chip.op.x],chip.ram);
   $55: loadIVx(chip.reg.i,chip.reg.v,chip.op.x,chip.ram);
   $65: loadVxI(chip.reg.v,chip.op.x,chip.reg.i,chip.ram);
    //writeln('No implementado');
  end;
end;

procedure drawPixels(display:TDisplay);
var
  i,j:byte;
begin
  for i:= 0 to vertical-1 do
    for j:= 0 to horizontal-1 do begin
      if(display[i][j] = 1)then
        DrawRectangle(j*factor,i*factor,factor,factor,RAYWHITE)
    end;
end;



procedure initOP(var op:TInstruction;ram:TRam;var pc:word);
begin
  op.inst:= (ram[pc] shl 8) + ram[pc + 1];
  op.nnn:= op.inst and $FFF;
  op.nn:= op.inst and $00FF;
  op.n:= op.inst and $0F;
  op.x:= (op.inst and $0F00) shr 8;
  op.y:= (op.inst and $00F0) shr 4;
  if(pc < 4094)then
    pc:= pc + 2;

end;

{Carga la llamada a funciones en un array para poder procesar cada instruccion sin tener
que usar un if/else
}
procedure cargarProceso(var inst:TarrF);
begin
  inst[0]:= @caseIns0;
  inst[1]:= @jump;
  inst[2]:= @callAddr;
  inst[3]:= @seVxByte;
  inst[4]:= @sneVxByte;
  inst[5]:= @seVxVy;
  inst[6]:= @loadVxByte;
  inst[7]:= @addVxByte;
  inst[8]:= @caseIns8;
  inst[9]:= @sneVxVy;
  inst[10]:= @loadIaddr;
  inst[11]:= @jumpVaddr;
  inst[12]:= @randomVxByte;
  inst[13]:= @drawXYN;
  inst[14]:= @caseInsE;
  inst[15]:= @caseInsF;
end;

procedure leerTecla(var keys:TKey);
begin
  keys[0]:= IsKeyDown(KEY_ONE);
  keys[1]:= IsKeyDown(KEY_TWO);
  keys[2]:= IsKeyDown(KEY_Three);
  keys[3]:= IsKeyDown(KEY_Four);
  keys[4]:= IsKeyDown(KEY_A);
  keys[5]:= IsKeyDown(KEY_W);
  keys[6]:= IsKeyDown(KEY_D);
  keys[7]:= IsKeyDown(KEY_S);
  keys[8]:= IsKeyDown(KEY_Q);
  keys[9]:= IsKeyDown(KEY_R);
  keys[10]:= IsKeyDown(KEY_E);
  keys[11]:= IsKeyDown(KEY_F);
  keys[12]:= IsKeyDown(KEY_Z);
  keys[13]:= IsKeyDown(KEY_X);
  keys[14]:= IsKeyDown(KEY_C);
  keys[15]:= IsKeyDown(KEY_V);
end;

var
  f: TFB;
  chip:Tchip8;
  instr:TarrF;
begin
  randomize;
  chip.reg.pc:= 512;
  chip.reg.sp:= 0;
  //initDisplay(chip.display);
  //Se inicializan el array de teclas
  initKey(chip.keys);
  cargarFont(chip.ram);
  cargarRom(f,chip.reg.pc,chip.ram);
  cargarProceso(instr);
  InitWindow(horizontal*factor,vertical*factor,'Emulador Chip-8');
  SetTargetFPS(60);
  
  while(not WindowShouldClose())do begin
    BeginDrawing();
    //writeln(Format('PC=%4x OP=%4x', [chip.reg.pc, chip.op.inst]));
    initOP(chip.op,chip.ram,chip.reg.pc);
    leerTecla(chip.keys);
    {Ejecuta la instrucion almacenada en la posicion del array
    Se hace un corrimiento de 12 bit para obtener el indice del array}
    instr[chip.op.inst shr 12](chip);
    //Dibuja los Sprite
    drawPixels(chip.display);
    ClearBackground(black);
    EndDrawing();
  end;
  CloseWindow();
end.
