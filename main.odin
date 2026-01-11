package main
import "core:fmt"
import "core:math/rand"
import "core:mem"
import "core:strings"
import "core:time"
import SDL "vendor:sdl2"
import "vendor:sdl2/ttf"

WIDTH :: 10
HEIGHT :: 22
VISIBLE_HEIGHT :: 20
GRID_SIZE :: 30

FRAMES_PER_DROP :: [?]u8 {
	48,
	43,
	38,
	33,
	28,
	23,
	18,
	13,
	8,
	6,
	5,
	5,
	5,
	4,
	4,
	4,
	3,
	3,
	3,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	1,
}

TARGET_SECONDS_PER_FRAME :: 1.0 / 60.0

Tetromino :: struct {
	data: []u8,
	side: i32,
}

Color :: struct {
	r: u8,
	g: u8,
	b: u8,
	a: u8,
}

color :: proc(r: u8, g: u8, b: u8, a: u8) -> Color {
	result: Color
	result.r = r
	result.g = g
	result.b = b
	result.a = a
	return result
}

base_colors :: proc() -> [8]Color {
	base_colors: [8]Color = {
		color(0x28, 0x28, 0x28, 0xFF),
		color(0x2D, 0x99, 0x99, 0xFF),
		color(0x99, 0x99, 0x2D, 0xFF),
		color(0x99, 0x2D, 0x99, 0xFF),
		color(0x2D, 0x99, 0x51, 0xFF),
		color(0x99, 0x2D, 0x2D, 0xFF),
		color(0x2D, 0x63, 0x99, 0xFF),
		color(0x99, 0x63, 0x2D, 0xFF),
	}
	return base_colors
}

light_colors :: proc() -> [8]Color {
	light_colors: [8]Color = {
		color(0x28, 0x28, 0x28, 0xFF),
		color(0x44, 0xE5, 0xE5, 0xFF),
		color(0xE5, 0xE5, 0x44, 0xFF),
		color(0xE5, 0x44, 0xE5, 0xFF),
		color(0x44, 0xE5, 0x7A, 0xFF),
		color(0xE5, 0x44, 0x44, 0xFF),
		color(0x44, 0x95, 0xE5, 0xFF),
		color(0xE5, 0x95, 0x44, 0xFF),
	}
	return light_colors
}

dark_colors :: proc() -> [8]Color {
	dark_colors: [8]Color = {
		color(0x28, 0x28, 0x28, 0xFF),
		color(0x1E, 0x66, 0x66, 0xFF),
		color(0x66, 0x66, 0x1E, 0xFF),
		color(0x66, 0x1E, 0x66, 0xFF),
		color(0x1E, 0x66, 0x36, 0xFF),
		color(0x66, 0x1E, 0x1E, 0xFF),
		color(0x1E, 0x42, 0x66, 0xFF),
		color(0x66, 0x42, 0x1E, 0xFF),
	}
	return dark_colors
}

TETROMINO_1 :: []u8{0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0}

TETROMINO_2 :: []u8{2, 2, 2, 2}

TETROMINO_3 :: []u8{0, 0, 0, 3, 3, 3, 0, 3, 0}

TETROMINO_4 :: []u8{0, 0, 4, 4, 4, 4, 0, 0, 0}

TETROMINO_5 :: []u8{5, 0, 0, 5, 5, 5, 0, 0, 0}

TETROMINO_6 :: []u8{6, 6, 0, 0, 6, 6, 0, 0, 0}

TETROMINO_7 :: []u8{0, 7, 7, 7, 7, 0, 0, 0, 0}

tetr_1 :: Tetromino {
	data = TETROMINO_1,
	side = 4,
}
tetr_2 :: Tetromino {
	data = TETROMINO_2,
	side = 2,
}
tetr_3 :: Tetromino {
	data = TETROMINO_3,
	side = 3,
}
tetr_4 :: Tetromino {
	data = TETROMINO_4,
	side = 3,
}
tetr_5 :: Tetromino {
	data = TETROMINO_5,
	side = 3,
}
tetr_6 :: Tetromino {
	data = TETROMINO_6,
	side = 3,
}
tetr_7 :: Tetromino {
	data = TETROMINO_7,
	side = 3,
}
TETROMINOS :: [7]Tetromino{tetr_1, tetr_2, tetr_3, tetr_4, tetr_5, tetr_6, tetr_7}

Game_Phase :: enum {
	GAME_PHASE_START,
	GAME_PHASE_PLAY,
	GAME_PHASE_LINE,
	GAME_PHASE_GAMEOVER,
}

Piece_State :: struct {
	tetromino_index: u8,
	offset_row:      i32,
	offset_col:      i32,
	rotation:        i32,
}

Game_State :: struct {
	board:              [WIDTH * HEIGHT]u8,
	lines:              [HEIGHT]u8,
	pending_line_count: i32,
	line_count:         i32,
	points:             i32,
	piece:              Piece_State,
	phase:              Game_Phase,
	start_level:        i32,
	level:              i32,
	next_drop_time:     f32,
	highlight_end_time: f32,
	time:               f32,
}

Input_State :: struct {
	left:   u8,
	right:  u8,
	up:     u8,
	down:   u8,
	space:  u8,
	dleft:  i8,
	dright: i8,
	dup:    i8,
	ddown:  i8,
	dspace: i8,
}

Text_Allignment :: enum {
	TEXT_ALLIGN_LEFT,
	TEXT_ALLIGN_CENTER,
	TEXT_ALLIGN_RIGHT,
}

matrix_get :: proc(values: ^[WIDTH * HEIGHT]u8, width: i32, row: i32, col: i32) -> u8 {
	index: i32 = row * width + col
	return values[index]
}

matrix_set :: proc(values: ^[WIDTH * HEIGHT]u8, width: i32, row: i32, col: i32, value: u8) {
	index: i32 = row * width + col
	values^[index] = value
}

tetromino_get :: proc(tetromino: ^Tetromino, row: i32, col: i32, rotation: i32) -> u8 {
	side: i32 = tetromino.side
	switch rotation {
	case 0:
		return tetromino.data[row * side + col]
	case 1:
		return tetromino.data[(side - col - 1) * side + row]
	case 2:
		return tetromino.data[(side - row - 1) * side + (side - col - 1)]
	case 3:
		return tetromino.data[col * side + (side - row - 1)]
	}
	return 0
}

check_row_filled :: proc(values: ^[WIDTH * HEIGHT]u8, width: i32, row: i32) -> u8 {
	for col: i32 = 0; col < width; col += 1 {
		if matrix_get(values, width, row, col) == 0 {
			return 0
		}
	}
	return 1
}

check_row_empty :: proc(values: ^[WIDTH * HEIGHT]u8, width: i32, row: i32) -> u8 {
	for col: i32 = 0; col < width; col += 1 {
		if matrix_get(values, width, row, col) != 0 {
			return 0
		}
	}
	return 1
}

find_lines :: proc(
	values: ^[WIDTH * HEIGHT]u8,
	width: i32,
	height: i32,
	lines_out: ^[HEIGHT]u8,
) -> i32 {
	count: i32 = 0
	for row: i32 = 0; row < height; row += 1 {
		filled: u8 = check_row_filled(values, width, row)
		lines_out^[row] = filled
		count += i32(filled)
	}
	return count
}

clear_lines :: proc(values: ^[WIDTH * HEIGHT]u8, width: i32, height: i32, lines: ^[HEIGHT]u8) {
	src_row: i32 = height - 1
	for dst_row: i32 = height - 1; dst_row >= 0; dst_row -= 1 {
		for src_row > 0 && lines[src_row] != 0 {
			src_row -= 1
		}
		if src_row < 0 {
			mem.zero((rawptr(&(values[dst_row * width]))), int(width))
		} else {
			mem.copy(
				(rawptr(&(values[dst_row * width]))),
				(rawptr(&(values[src_row * width]))),
				int(width),
			)
			src_row -= 1
		}
	}
}

check_piece_valid :: proc(
	piece: ^Piece_State,
	board: ^[WIDTH * HEIGHT]u8,
	width: i32,
	height: i32,
) -> bool {
	tetrominos: [7]Tetromino = TETROMINOS
	tetromino: Tetromino = tetrominos[piece.tetromino_index]

	for row: i32 = 0; row < tetromino.side; row += 1 {
		for col: i32 = 0; col < tetromino.side; col += 1 {
			value: u8 = tetromino_get(&tetromino, row, col, piece.rotation)
			if value > 0 {
				board_row: i32 = piece.offset_row + row
				board_col: i32 = piece.offset_col + col
				if board_row < 0 || board_row >= height || board_col < 0 || board_col >= width {
					return false
				}
				if matrix_get(board, width, board_row, board_col) != 0 {
					return false
				}
			}
		}
	}
	return true
}

merge_piece :: proc(game: ^Game_State) {
	tetrominos: [7]Tetromino = TETROMINOS
	tetromino: Tetromino = tetrominos[game.piece.tetromino_index]
	for row: i32 = 0; row < tetromino.side; row += 1 {
		for col: i32 = 0; col < tetromino.side; col += 1 {
			value: u8 = tetromino_get(&tetromino, row, col, game.piece.rotation)
			if value != 0 {
				board_row: i32 = game.piece.offset_row + row
				board_col: i32 = game.piece.offset_col + col
				if board_row >= 0 && board_row < HEIGHT && board_col >= 0 && board_col < WIDTH {
					matrix_set(&game.board, WIDTH, board_row, board_col, value)
				}
			}
		}
	}
}

random_int :: proc(min: i32, max: i32) -> i32 {
	return rand.int32_range(min, max)
}

get_time_to_next_drop :: proc(state: ^Game_State) -> f32 {
	frames_per_drop: [30]u8 = FRAMES_PER_DROP
	level: i32
	if state.level > 29 {
		level = 29
	} else {
		level = state.level
	}
	return f32(frames_per_drop[level]) * TARGET_SECONDS_PER_FRAME
}

spawn_piece :: proc(game: ^Game_State) {
	game.piece = {}
	game.piece.tetromino_index = u8(random_int(0, i32(len(TETROMINOS))))
	game.piece.offset_row = 0
	game.piece.offset_col = WIDTH / 2 - 2
	game.next_drop_time = game.time + get_time_to_next_drop(game)
}

soft_drop :: proc(game: ^Game_State) -> bool {
	game.piece.offset_row += 1
	if !check_piece_valid(&game.piece, &game.board, WIDTH, HEIGHT) {
		game.piece.offset_row -= 1
		merge_piece(game)
		spawn_piece(game)
		return false
	}
	game.next_drop_time = game.time + get_time_to_next_drop(game)
	return true
}

compute_points :: proc(game: ^Game_State) -> i32 {
	switch game.line_count {
	case 1:
		return 40 * (game.level + 1)
	case 2:
		return 100 * (game.level + 1)
	case 3:
		return 300 * (game.level + 1)
	case 4:
		return 1200 * (game.level + 1)
	}
	return 0
}

get_lines_for_next_level :: proc(game: ^Game_State) -> i32 {
	first_level_up_limit: i32 = min(
		(game.start_level * 10 + 10),
		max(100, (game.start_level * 10 - 50)),
	)
	if game.level == game.start_level {
		return first_level_up_limit
	}
	diff: i32 = game.level - game.start_level
	return first_level_up_limit + diff * 10
}

update_game_start :: proc(game: ^Game_State, input: ^Input_State) {
	if input.dup > 0 {
		game.start_level += 1
	}
	if input.ddown > 0 && game.start_level > 0 {
		game.start_level -= 1
	}
	if input.dspace > 0 {
		mem.zero(rawptr(&game.board), WIDTH * HEIGHT)
		game.level = game.start_level
		game.line_count = 0
		game.points = 0
		spawn_piece(game)
		game.phase = Game_Phase.GAME_PHASE_PLAY
	}
}

update_game_gameover :: proc(game: ^Game_State, input: ^Input_State) {
	if input.dspace > 0 {
		game.phase = Game_Phase.GAME_PHASE_START
	}
}

update_game_line :: proc(game: ^Game_State) {
	if game.time >= game.highlight_end_time {
		clear_lines(&game.board, WIDTH, HEIGHT, &game.lines)
		game.line_count += game.pending_line_count
		game.points += compute_points(game)
		lines_for_next_level: i32 = get_lines_for_next_level(game)
		if game.line_count >= lines_for_next_level {
			game.level += 1
		}
		game.phase = Game_Phase.GAME_PHASE_PLAY
	}
}


update_game_play :: proc(game: ^Game_State, input: ^Input_State) {
	piece: Piece_State = game.piece
	if input.dleft > 0 && check_piece_valid(&piece, &game.board, WIDTH, HEIGHT) {
		piece.offset_col -= 1
		if !(check_piece_valid(&piece, &game.board, WIDTH, HEIGHT)) {
			piece.offset_col += 1
		}
	}
	if input.dright > 0 && check_piece_valid(&piece, &game.board, WIDTH, HEIGHT) {
		piece.offset_col += 1
		if !(check_piece_valid(&piece, &game.board, WIDTH, HEIGHT)) {
			piece.offset_col -= 1
		}
	}
	if input.dup > 0 && check_piece_valid(&piece, &game.board, WIDTH, HEIGHT) {
		piece.rotation = (piece.rotation + 1) % 4
		if !(check_piece_valid(&piece, &game.board, WIDTH, HEIGHT)) {
			piece.rotation = (piece.rotation + 3) % 4
		}
	}
	if check_piece_valid(&piece, &game.board, WIDTH, HEIGHT) {
		game.piece = piece
	}
	if input.ddown > 0 {
		soft_drop(game)
	}
	if input.dspace > 0 {
		for (soft_drop(game)) {}
	}
	for game.time >= game.next_drop_time {
		soft_drop(game)
	}

	game.pending_line_count = find_lines(&game.board, WIDTH, HEIGHT, &game.lines)
	if game.pending_line_count > 0 {
		game.phase = Game_Phase.GAME_PHASE_LINE
		game.highlight_end_time = game.time + 0.5
	}
	game_over_row: i32 = 0
	if check_row_empty(&game.board, WIDTH, game_over_row) == 0 {
		game.phase = Game_Phase.GAME_PHASE_GAMEOVER
	}
}


update_game :: proc(game: ^Game_State, input: ^Input_State) {
	switch game.phase {
	case Game_Phase.GAME_PHASE_START:
		update_game_start(game, input)
	case Game_Phase.GAME_PHASE_PLAY:
		update_game_play(game, input)
		break
	case Game_Phase.GAME_PHASE_LINE:
		update_game_line(game)
	case Game_Phase.GAME_PHASE_GAMEOVER:
		update_game_gameover(game, input)
	}
}

fill_rect :: proc(renderer: ^SDL.Renderer, x: i32, y: i32, width: i32, height: i32, color: Color) {
	rect: SDL.Rect = {}
	rect.x = x
	rect.y = y
	rect.w = width
	rect.h = height
	SDL.SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a)
	SDL.RenderFillRect(renderer, &rect)
}

draw_rect :: proc(renderer: ^SDL.Renderer, x: i32, y: i32, width: i32, height: i32, color: Color) {
	rect: SDL.Rect = {}
	rect.x = x
	rect.y = y
	rect.w = width
	rect.h = height
	SDL.SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a)
	SDL.RenderDrawRect(renderer, &rect)
}

draw_string :: proc(
	renderer: ^SDL.Renderer,
	font: ^ttf.Font,
	text: cstring,
	x: i32,
	y: i32,
	allignment: Text_Allignment,
	color: Color,
) {
	sdl_color: SDL.Color = {color.r, color.g, color.b, color.a}
	surface: ^SDL.Surface = ttf.RenderText_Solid(font, text, sdl_color)
	texture: ^SDL.Texture = SDL.CreateTextureFromSurface(renderer, surface)
	rect: SDL.Rect = {
		w = surface.w,
		h = surface.h,
		y = y,
	}
	empty_rect: SDL.Rect = {}
	switch allignment {
	case Text_Allignment.TEXT_ALLIGN_LEFT:
		rect.x = x
	case Text_Allignment.TEXT_ALLIGN_CENTER:
		rect.x = x - surface.w / 2
	case Text_Allignment.TEXT_ALLIGN_RIGHT:
		rect.x = x - surface.w
	}
	SDL.RenderCopy(renderer, texture, &empty_rect, &rect)
	SDL.FreeSurface(surface)
	SDL.DestroyTexture(texture)
}

draw_cell :: proc(
	renderer: ^SDL.Renderer,
	row: i32,
	col: i32,
	value: u8,
	offset_x: i32,
	offset_y: i32,
	outline: bool = false,
) {
	base_color: Color = base_colors()[value]
	light_color: Color = light_colors()[value]
	dark_color: Color = dark_colors()[value]

	edge: i32 = GRID_SIZE / 8
	x: i32 = col * GRID_SIZE + offset_x
	y: i32 = row * GRID_SIZE + offset_y

	if outline {
		draw_rect(renderer, x, y, GRID_SIZE, GRID_SIZE, dark_color)
		return
	}
	fill_rect(renderer, x, y, GRID_SIZE, GRID_SIZE, dark_color)
	fill_rect(renderer, x + edge, y, GRID_SIZE - edge, GRID_SIZE, light_color)
	fill_rect(renderer, x + edge, y + edge, GRID_SIZE - edge * 2, GRID_SIZE - edge * 2, base_color)
}

draw_piece :: proc(
	renderer: ^SDL.Renderer,
	piece: ^Piece_State,
	offset_x: i32,
	offset_y: i32,
	outline: bool = false,
) {
	tetrominos: [7]Tetromino = TETROMINOS
	tetromino: Tetromino = tetrominos[piece.tetromino_index]
	for row: i32 = 0; row < tetromino.side; row += 1 {
		for col: i32 = 0; col < tetromino.side; col += 1 {
			value: u8 = tetromino_get(&tetromino, row, col, piece.rotation)
			if value != 0 {
				draw_cell(
					renderer,
					row + piece.offset_row,
					col + piece.offset_col,
					value,
					offset_x,
					offset_y,
					outline,
				)
			}
		}
	}
}

draw_board :: proc(
	renderer: ^SDL.Renderer,
	board: ^[WIDTH * HEIGHT]u8,
	width: i32,
	height: i32,
	offset_x: i32,
	offset_y: i32,
) {
	fill_rect(
		renderer,
		offset_x,
		offset_y,
		width * GRID_SIZE,
		height * GRID_SIZE,
		base_colors()[0],
	)
	for row: i32 = 0; row < height; row += 1 {
		for col: i32 = 0; col < width; col += 1 {
			value: u8 = matrix_get(board, width, row, col)
			if value != 0 {
				draw_cell(renderer, row, col, value, offset_x, offset_y, false)
			}
		}
	}
}

render_game :: proc(game: ^Game_State, renderer: ^SDL.Renderer, font: ^ttf.Font) {
	highlight_color: Color = color(0xFF, 0xFF, 0xFF, 0xFF)
	padding_y: i32 = 60
	draw_board(renderer, &game.board, WIDTH, HEIGHT, 0, padding_y)

	if game.phase == Game_Phase.GAME_PHASE_PLAY {
		draw_piece(renderer, &game.piece, 0, padding_y, false)
		piece: Piece_State = game.piece
		for check_piece_valid(&piece, &game.board, WIDTH, HEIGHT) {
			piece.offset_row += 1
		}
		piece.offset_row -= 1
		draw_piece(renderer, &piece, 0, padding_y, true)
	}

	if game.phase == Game_Phase.GAME_PHASE_LINE {
		for row: i32 = 0; row < HEIGHT; row += 1 {
			if game.lines[row] != 0 {
				x: i32 = 0
				y: i32 = row * GRID_SIZE + padding_y
				fill_rect(renderer, x, y, WIDTH * GRID_SIZE, GRID_SIZE, highlight_color)
			}
		}
	} else if game.phase == Game_Phase.GAME_PHASE_GAMEOVER {
		x: i32 = WIDTH * GRID_SIZE / 2
		y: i32 = HEIGHT * GRID_SIZE / 2
		// draw_string(renderer, font, "GAME OVER", x, y, Text_Allignment.TEXT_ALLIGN_CENTER, highlight_color)
	} else if game.phase == Game_Phase.GAME_PHASE_START {
		x: i32 = WIDTH * GRID_SIZE / 2
		y: i32 = HEIGHT * GRID_SIZE / 2
		// draw_string(renderer, font, "PRESS START", x, y, Text_Allignment.TEXT_ALLIGN_CENTER, highlight_color)
		// formatted_string: cstring = fmt.ctprintf("STARTING LEVEL: {game.start_level}")
		// draw_string(renderer, font, formatted_string, x, y + 32, Text_Allignment.TEXT_ALLIGN_CENTER, highlight_color)
		// defer delete(formatted_string)
	}
	margin_y: i32 = 60
	fill_rect(
		renderer,
		0,
		margin_y,
		WIDTH * GRID_SIZE,
		(HEIGHT - VISIBLE_HEIGHT) * GRID_SIZE,
		color(0x00, 0x00, 0x00, 0x00),
	)
	// formatted_string1: cstring = fmt.ctprintf("LEVEL: {game.level}")
	// draw_string(renderer, font, formatted_string1, 5, 5, Text_Allignment.TEXT_ALLIGN_LEFT, highlight_color)
	// defer delete(formatted_string1)
	// formatted_string2: cstring = fmt.ctprintf("SCORE: {game.points}")
	// draw_string(renderer, font, formatted_string2, 5, 32, Text_Allignment.TEXT_ALLIGN_LEFT, highlight_color)
	// defer delete(formatted_string2)
	// formatted_string3: cstring = fmt.ctprintf("LINES: {game.line_count}")
	// draw_string(renderer, font, formatted_string3, 5, 64, Text_Allignment.TEXT_ALLIGN_LEFT, highlight_color)
	// defer delete(formatted_string3)

}
main :: proc() {
	WINDOW_HEIGHT :: 720
	WINDOW_WIDTH :: 300

	window := SDL.CreateWindow(
		"Tetris",
		SDL.WINDOWPOS_UNDEFINED,
		SDL.WINDOWPOS_UNDEFINED,
		WINDOW_WIDTH,
		WINDOW_HEIGHT,
		{.OPENGL},
	)

	if window == nil {
		fmt.eprintln("Failed to create a window")
		return
	}
	defer SDL.DestroyWindow(window)

	renderer := SDL.CreateRenderer(window, -1, {.ACCELERATED, .PRESENTVSYNC})
	defer SDL.DestroyRenderer(renderer)

	font: ^ttf.Font = ttf.OpenFont("Gilroy_Light.ttf", 22)
	defer ttf.CloseFont(font)

	game: Game_State
	spawn_piece(&game)
	input: Input_State
	game.start_level = 1
	game.level = 1

	//game.piece.tetromino_index = 0
	key_count: i32
	loop: for {
		game.time = f32(SDL.GetTicks()) / 1000.0
		e: SDL.Event
		for SDL.PollEvent(&e) {
			#partial switch e.type {
			case .QUIT:
				{
					break loop
				}
			}
		}
		key_states: = SDL.GetKeyboardState(&key_count)
		prev_input: Input_State = input

		input.left = key_states[SDL.Scancode.LEFT]
		input.right = key_states[SDL.Scancode.RIGHT]
		input.up = key_states[SDL.Scancode.UP]
		input.down = key_states[SDL.Scancode.DOWN]
		input.space = key_states[SDL.Scancode.SPACE]

		input.dleft = i8(input.left - prev_input.left)
		input.dright = i8(input.right - prev_input.right)
		input.dup = i8(input.up - prev_input.up)
		input.ddown = i8(input.down - prev_input.down)
		input.dspace = i8(input.space - prev_input.space)

		SDL.SetRenderDrawColor(renderer, 0, 0, 0, 0)
		SDL.RenderClear(renderer)
		update_game(&game, &input)
		render_game(&game, renderer, font)
		SDL.RenderPresent(renderer)
		time.sleep(1000000000 / 60)
	}
	SDL.Quit()
}
