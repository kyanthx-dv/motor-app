import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tema.dart';

/// Le um caminho de SVG com letras absolutas (M, L, Q, C, Z).
Path caminhoSvg(String d) {
  final p = Path();
  for (final m in _pedaco.allMatches(d)) {
    final n = [for (final x in _numero.allMatches(m[2]!)) double.parse(x[0]!)];
    switch (m[1]) {
      case 'M':
        p.moveTo(n[0], n[1]);
      case 'L':
        p.lineTo(n[0], n[1]);
      case 'Q':
        p.quadraticBezierTo(n[0], n[1], n[2], n[3]);
      case 'C':
        p.cubicTo(n[0], n[1], n[2], n[3], n[4], n[5]);
      default:
        p.close();
    }
  }
  return p;
}

final _pedaco = RegExp(r'([MLQCZ])([^MLQCZ]*)');
final _numero = RegExp(r'-?[\d.]+');

/// Os icones da Veyra, num quadro de 24.
class Ic {
  static const coracao = 'M12 20C5 15 3.5 12 3.5 9C3.53 6.93 4.96 5.15 6.97 4.68C8.98 4.21 11.05 5.16 12 7C12.95 5.16 15.02 4.21 17.03 4.68C19.04 5.15 20.47 6.93 20.5 9C20.5 12 19 15 12 20Z';
  static const ajustes = 'M4 7L13 7M17 7L20 7M17.2 7C17.2 8.22 16.22 9.2 15 9.2C13.78 9.2 12.8 8.22 12.8 7C12.8 5.78 13.78 4.8 15 4.8C16.22 4.8 17.2 5.78 17.2 7M4 17L7 17M11 17L20 17M11.2 17C11.2 18.22 10.22 19.2 9 19.2C7.78 19.2 6.8 18.22 6.8 17C6.8 15.78 7.78 14.8 9 14.8C10.22 14.8 11.2 15.78 11.2 17';
  static const conversa = 'M4 5L20 5L20 16L13 16L8.5 20L8.5 16L4 16L4 5ZM8.5 10.5L8.51 10.5M12 10.5L12.01 10.5M15.5 10.5L15.51 10.5';
  static const toque = 'M9 11.5L9 5.5C9 4.67 9.67 4 10.5 4C11.33 4 12 4.67 12 5.5L12 10.5L16.8 11.6C17.9 11.9 18.6 12.9 18.4 14L17.6 18.4C17.4 19.6 16.4 20.5 15.2 20.5L11.8 20.5C10.9 20.5 10.1 20.1 9.6 19.4L6 14.6C5.5 13.9 5.7 13 6.4 12.6C7 12.2 7.7 12.3 8.2 12.8L9 13.6L9 11.5Z';
  static const blocos = 'M4 4L8 4L8 5.5L12 5.5L12 4L18 4L18 10L12 10L12 11.5L8 11.5L8 10L4 10L4 4ZM4 14L8 14L8 15.5L12 15.5L12 14L20 14L20 20L4 20L4 14Z';
  static const trocar = 'M8 10L12 6L16 10M8 14L12 18L16 14';
  static const mudo = 'M4 9L8 9L13 5L13 19L8 15L4 15L4 9ZM17 9.5L21.5 14.5M21.5 9.5L17 14.5';
  static const relogio = 'M12 20C16.42 20 20 16.42 20 12C20 7.58 16.42 4 12 4C7.58 4 4 7.58 4 12C4 16.42 7.58 20 12 20ZM12 8L12 12L15 14';
  static const estrela = 'M12 3L14.7 8.9L21 9.6L16.3 13.9L17.6 20.2L12 17L6.4 20.2L7.7 13.9L3 9.6L9.3 8.9L12 3Z';
  static const pluma = 'M20.9 2.7C9.7 3.6 4.7 9.2 6.2 15.7C6.4 16.5 6.8 17.2 7.3 17.3C15 18 20.6 12.5 20.9 2.7ZM3.3 20.8L14 10';
  static const comentar = 'M4 5L20 5L20 16L10 16L6 19.5L6 16L4 16L4 5Z';
  static const tocar = 'M7 4.5L7 19.5L19 12L7 4.5Z';
  static const mais = 'M12 5L12 19M5 12L19 12';
  static const seta = 'M9 5L16 12L9 19';
  static const voltar = 'M15 5L8 12L15 19';
  static const guardar = 'M6 4L18 4L18 20L12 15.5L6 20L6 4Z';
  static const buscar = 'M10.5 17C14.09 17 17 14.09 17 10.5C17 6.91 14.09 4 10.5 4C6.91 4 4 6.91 4 10.5C4 14.09 6.91 17 10.5 17ZM15.5 15.5L20 20';
  static const sino = 'M6 17L6 10.5C6 7.19 8.69 4.5 12 4.5C15.31 4.5 18 7.19 18 10.5L18 17L19.5 18.5L4.5 18.5L6 17ZM10 21L14 21';
  static const lapis = 'M4 20L5 15.5L16 4.5L19.5 8L8.5 19L4 20Z';
  static const config = 'M12 15.2C13.77 15.2 15.2 13.77 15.2 12C15.2 10.23 13.77 8.8 12 8.8C10.23 8.8 8.8 10.23 8.8 12C8.8 13.77 10.23 15.2 12 15.2ZM19 12.9L19 11.1L21 9.6L19 6.2L16.7 7.1L15.1 6.2L14.7 4L9.3 4L8.9 6.2L7.3 7.1L5 6.2L3 9.6L5 11.1L5 12.9L3 14.4L5 17.8L7.3 16.9L8.9 17.8L9.3 20L14.7 20L15.1 17.8L16.7 16.9L19 17.8L21 14.4L19 12.9Z';
  static const inicio = 'M4 11L12 4L20 11L20 20L14.5 20L14.5 14L9.5 14L9.5 20L4 20L4 11Z';
  static const comunidade = 'M4 4L16 4L16 13L8 13L4 16.5L4 4ZM19 9L20.5 9L20.5 20.5L16.5 17L9.5 17';
  static const videos = 'M4 5L20 5L20 19L4 19L4 5ZM10 9L10 15L15 12L10 9Z';
  static const fechar = 'M6 6L18 18M18 6L6 18';
  static const certo = 'M5 12.5L9.5 17L19 7.5';
  static const imagem = 'M4 5L20 5L20 19L4 19L4 5ZM4 15L9 11L13 14L16 12L20 15';
  static const bandeira = 'M6 21L6 4M6 5L18 5L15 9L18 13L6 13';
  static const bloquear = 'M12 20C16.42 20 20 16.42 20 12C20 7.58 16.42 4 12 4C7.58 4 4 7.58 4 12C4 16.42 7.58 20 12 20ZM6.5 6.5L17.5 17.5';
  static const escudo = 'M12 4L19 6.5L19 12C19 16 16 19 12 20.5C8 19 5 16 5 12L5 6.5L12 4ZM9 12L11.2 14.2L15.2 10';
  static const documento = 'M6 3.5L14 3.5L18 7.5L18 20.5L6 20.5L6 3.5ZM9 11L15 11M9 15L15 15';
  static const pontos = 'M5 12L5.01 12M12 12L12.01 12M19 12L19.01 12';
  static const olho = 'M2.5 12C5 7.5 8.3 5.5 12 5.5C15.7 5.5 19 7.5 21.5 12C19 16.5 15.7 18.5 12 18.5C8.3 18.5 5 16.5 2.5 12ZM12 14.8C13.55 14.8 14.8 13.55 14.8 12C14.8 10.45 13.55 9.2 12 9.2C10.45 9.2 9.2 10.45 9.2 12C9.2 13.55 10.45 14.8 12 14.8Z';
  static const olhoFechado = 'M2.5 12C5 7.5 8.3 5.5 12 5.5C15.7 5.5 19 7.5 21.5 12C19 16.5 15.7 18.5 12 18.5C8.3 18.5 5 16.5 2.5 12ZM12 14.8C13.55 14.8 14.8 13.55 14.8 12C14.8 10.45 13.55 9.2 12 9.2C10.45 9.2 9.2 10.45 9.2 12C9.2 13.55 10.45 14.8 12 14.8ZM4 4L20 20';
  static const enviar = 'M4 12L20 4L14 20L11 14L4 12Z';
  static const pessoa = 'M12 12C14.21 12 16 10.21 16 8C16 5.79 14.21 4 12 4C9.79 4 8 5.79 8 8C8 10.21 9.79 12 12 12ZM4.5 20C5.5 16 8.5 14.5 12 14.5C15.5 14.5 18.5 16 19.5 20';
  static const paleta = 'M12 4C7.58 4 4 7.58 4 12C4 16.42 7.58 20 12 20C13.5 20 14 19 13.5 17.8C12.9 16.3 13.9 15 15.5 15L18 15C18.59 15.01 19.15 14.76 19.53 14.31C19.92 13.87 20.09 13.28 20 12.7C19.5 7.5 16 4 12 4ZM8 11L8.01 11M11 8L11.01 8M15 9L15.01 9';
  static const ajuda = 'M12 20C16.42 20 20 16.42 20 12C20 7.58 16.42 4 12 4C7.58 4 4 7.58 4 12C4 16.42 7.58 20 12 20ZM9.5 9.5C9.5 8.12 10.62 7 12 7C13.38 7 14.5 8.12 14.5 9.5C14.5 11.3 12 11.5 12 13M12 16.3L12.01 16.3';
  static const criar = 'M5 3.5L19 3.5C19.83 3.5 20.5 4.17 20.5 5L20.5 19C20.5 19.83 19.83 20.5 19 20.5L5 20.5C4.17 20.5 3.5 19.83 3.5 19L3.5 5C3.5 4.17 4.17 3.5 5 3.5ZM12 8L12 16M8 12L16 12';
  static const pincel = 'M4 20C7 20 9 19 9 16.5L19.5 6L18 4.5L7.5 15C5 15 4 17 4 20Z';
  static const borracha = 'M8 19L4 15L14 5L20 11L12 19L8 19ZM9 10L15 16M8 19L20 19';
  static const balde = 'M5 12L12 5L19 12L12 19L5 12ZM12 5L9.5 2.5M20 15C21.5 17 21.5 19 20 19C18.5 19 18.5 17 20 15Z';
  static const gotas = 'M14 6L18 10M12.5 7.5L16.5 11.5L8 20L4 20L4 16L12.5 7.5ZM15 5L16.5 3.5C17.33 2.67 18.67 2.67 19.5 3.5C20.33 4.33 20.33 5.67 19.5 6.5L18 8';
  static const formas = 'M4 4L13 4L13 13L4 13L4 4ZM15.5 21C18.54 21 21 18.54 21 15.5C21 12.46 18.54 10 15.5 10C12.46 10 10 12.46 10 15.5C10 18.54 12.46 21 15.5 21Z';
  static const selecionar = 'M4 8L4 4L8 4M16 4L20 4L20 8M20 16L20 20L16 20M8 20L4 20L4 16';
  static const desfazer = 'M9 7L5 11L9 15M5 11L14 11C16.76 11 19 13.24 19 16C19 18.76 16.76 21 14 21L12 21';
  static const refazer = 'M15 7L19 11L15 15M19 11L10 11C7.24 11 5 13.24 5 16C5 18.76 7.24 21 10 21L12 21';
  static const camadas = 'M12 4L20 8.5L12 13L4 8.5L12 4ZM4 13L12 17.5L20 13';
  static const menos = 'M5 12L19 12';
  static const cima = 'M6 15L12 9L18 15';
  static const baixo = 'M6 9L12 15L18 9';
  static const juntar = 'M4 8L20 8M4 16L20 16M12 3L12 6M12 21L12 18M10 11L12 13L14 11';
  static const retangulo = 'M4 6L20 6L20 18L4 18L4 6Z';
  static const elipse = 'M12 19C16.42 19 20 15.87 20 12C20 8.13 16.42 5 12 5C7.58 5 4 8.13 4 12C4 15.87 7.58 19 12 19Z';
  static const linha = 'M5 19L19 5';
  static const varinha = 'M4 20L14 10M17 3L17 7M15 5L19 5M20 11L20 14M18.5 12.5L21.5 12.5';
  static const virarH = 'M12 4L12 20M9 7L4 17L9 17L9 7ZM15 7L20 17L15 17L15 7Z';
  static const virarV = 'M4 12L20 12M7 9L17 4L17 9L7 9ZM7 15L17 20L17 15L7 15Z';
  static const girar = 'M19 12C18.98 15.28 16.69 18.11 13.49 18.8C10.28 19.5 7.03 17.88 5.65 14.9C4.27 11.93 5.14 8.39 7.75 6.4C10.35 4.41 13.99 4.49 16.5 6.6M17 3L17 7L13 7';
  static const grade = 'M4 4L20 4L20 20L4 20L4 4ZM4 9.3L20 9.3M4 14.7L20 14.7M9.3 4L9.3 20M14.7 4L14.7 20';
  static const baixar = 'M12 4L12 15M8 11L12 15L16 11M5 20L19 20';
  static const animar = 'M3 12L7 12L10 5L14 19L17 12L21 12';
  static const letra = 'M4 6L20 6M4 12L15 12M4 18L11 18';
  static const sair = 'M10 4L5 4L5 20L10 20M14 8L18 12L14 16M18 12L9 12';
  static const lixo = 'M5 7L19 7M9 7L9 4.5L15 4.5L15 7M7 7L8 20L16 20L17 7M10.5 11L10.5 16M13.5 11L13.5 16';
  static const cadeado = 'M6 11L18 11L18 20L6 20L6 11ZM8.5 11L8.5 8C8.5 6.07 10.07 4.5 12 4.5C13.93 4.5 15.5 6.07 15.5 8L15.5 11';
  static const aviso = 'M12 4L21 20L3 20L12 4ZM12 10L12 14M12 17L12.01 17';
  static const abrir = 'M14 5L19 5L19 10M19 5L11 13M17 14L17 19L5 19L5 7L10 7';
  static const pausa = 'M8 5L8 19M16 5L16 19';
  static const controle = 'M7 8L17 8C19.2 8 21 9.8 21 12L21 14C21 15.66 19.66 17 18 17C16.9 17 16 16.5 15.5 15.7L14.5 14L9.5 14L8.5 15.7C8 16.5 7.1 17 6 17C4.34 17 3 15.66 3 14L3 12C3 9.8 4.8 8 7 8ZM8 10L8 13M6.5 11.5L9.5 11.5M16 11.5L16.01 11.5';
  static const podio = 'M4 20L4 12L9 12L9 20M9 20L9 5L15 5L15 20M15 20L15 9L20 9L20 20M3 20L21 20';
  static const cubo = 'M4 7L12 3L20 7L20 17L12 21L4 17L4 7ZM4 7L12 11L20 7M12 11L12 21';
  static const globo = 'M12 20C16.42 20 20 16.42 20 12C20 7.58 16.42 4 12 4C7.58 4 4 7.58 4 12C4 16.42 7.58 20 12 20ZM4 12L20 12M12 4C15 7 15 17 12 20C9 17 9 7 12 4Z';
  static const elo = 'M9.5 14.5L14.5 9.5M11 7L13.5 4.5C15.16 2.84 17.84 2.84 19.5 4.5C21.16 6.16 21.16 8.84 19.5 10.5L17 13M13 17L10.5 19.5C8.84 21.16 6.16 21.16 4.5 19.5C2.84 17.84 2.84 15.16 4.5 13.5L7 11';
  static const coroa = 'M4.5 18.5L19.5 18.5L21 7.5L16 11.5L12 5L8 11.5L3 7.5L4.5 18.5Z';
  static const frasco = 'M9 3.5L15 3.5M10 3.5L10 9.5L4.8 18.6C4.3 19.6 4.9 20.5 6 20.5L18 20.5C19.1 20.5 19.7 19.6 19.2 18.6L14 9.5L14 3.5M7.6 14.5L16.4 14.5';
  static const megafone = 'M4 10L4 14L8 14L16 18.5L16 5.5L8 10L4 10ZM8.5 14L9.5 19M19 10C20 11 20 13 19 14';
  static const presente = 'M4 11L20 11L20 20L4 20L4 11ZM3 7.5L21 7.5L21 11L3 11L3 7.5ZM12 7.5L12 20M12 7.5C9 7.5 7 6 7.5 4.5C8 3 11 4 12 7.5C13 4 16 3 16.5 4.5C17 6 15 7.5 12 7.5Z';
  static const menu = 'M4 7L20 7M4 12L20 12M4 17L20 17';
  static const selo = 'M12 20.5C16.7 20.5 20.5 16.7 20.5 12C20.5 7.3 16.7 3.5 12 3.5C7.3 3.5 3.5 7.3 3.5 12C3.5 16.7 7.3 20.5 12 20.5ZM8.3 12.3L11 15L15.9 9.6';
  static const compartilhar = 'M12 15L12 4M8 7.5L12 4L16 7.5M5 12L5 20L19 20L19 12';
  static const copiar = 'M9 9L20 9L20 20L9 20L9 9ZM15 9L15 4L4 4L4 15L9 15';
}

/// Icones cheios, para os titulos das caixas do editor.
class Ch {
  static const lugar = 'M12 1L16.5 6L14 6L14 10L18 10L18 7.5L23 12L18 16.5L18 14L14 14L14 18L16.5 18L12 23L7.5 18L10 18L10 14L6 14L6 16.5L1 12L6 7.5L6 10L10 10L10 6L7.5 6Z';
  static const paleta = 'M12 2C10.24 2 8.52 2.46 7 3.34C5.48 4.22 4.22 5.48 3.34 7C2.46 8.52 2 10.24 2 12C2 13.76 2.46 15.48 3.34 17C4.22 18.52 5.48 19.78 7 20.66C8.52 21.54 10.24 22 12 22C14 22 14.5 20.5 14 19.2C13.5 17.8 14.4 16.5 16 16.5L18 16.5C18.7 16.5 19.39 16.32 20 15.96C20.61 15.61 21.11 15.11 21.46 14.5C21.82 13.89 22 13.2 22 12.5C22 6.5 17.5 2 12 2ZM7 13.5C6.74 13.5 6.49 13.44 6.26 13.33C6.03 13.22 5.83 13.06 5.67 12.86C5.51 12.66 5.4 12.43 5.34 12.18C5.29 11.93 5.29 11.67 5.34 11.42C5.4 11.17 5.51 10.94 5.67 10.74C5.83 10.54 6.03 10.38 6.26 10.27C6.49 10.16 6.74 10.1 7 10.1C7.3 10.1 7.59 10.18 7.85 10.33C8.11 10.48 8.32 10.69 8.47 10.95C8.62 11.21 8.7 11.5 8.7 11.8C8.7 12.1 8.62 12.39 8.47 12.65C8.32 12.91 8.11 13.12 7.85 13.27C7.59 13.42 7.3 13.5 7 13.5ZM10.5 8.2C10.24 8.2 9.99 8.14 9.76 8.03C9.53 7.92 9.33 7.76 9.17 7.56C9.01 7.36 8.9 7.13 8.84 6.88C8.79 6.63 8.79 6.37 8.84 6.12C8.9 5.87 9.01 5.64 9.17 5.44C9.33 5.24 9.53 5.08 9.76 4.97C9.99 4.86 10.24 4.8 10.5 4.8C10.8 4.8 11.09 4.88 11.35 5.03C11.61 5.18 11.82 5.39 11.97 5.65C12.12 5.91 12.2 6.2 12.2 6.5C12.2 6.8 12.12 7.09 11.97 7.35C11.82 7.61 11.61 7.82 11.35 7.97C11.09 8.12 10.8 8.2 10.5 8.2ZM16 9C15.74 9 15.49 8.94 15.26 8.83C15.03 8.72 14.83 8.56 14.67 8.36C14.51 8.16 14.4 7.93 14.34 7.68C14.29 7.43 14.29 7.17 14.34 6.92C14.4 6.67 14.51 6.44 14.67 6.24C14.83 6.04 15.03 5.88 15.26 5.77C15.49 5.66 15.74 5.6 16 5.6C16.3 5.6 16.59 5.68 16.85 5.83C17.11 5.98 17.32 6.19 17.47 6.45C17.62 6.71 17.7 7 17.7 7.3C17.7 7.6 17.62 7.89 17.47 8.15C17.32 8.41 17.11 8.62 16.85 8.77C16.59 8.92 16.3 9 16 9Z';
  static const raio = 'M14 1L3 14L10 14L8 23L21 9L13 9Z';
  static const cubo = 'M12 1L22 6L12 11L2 6ZM2 8.3L11 12.8L11 23L2 18ZM22 8.3L13 12.8L13 23L22 18Z';
  static const som = 'M2 9L2 15L7 15L13 20L13 4L7 9ZM15.5 8.5L15.5 15.5C17 14.8 18 13.5 18 12C18 10.5 17 9.2 15.5 8.5ZM15.5 3.5L15.5 5.9C16.5 6.27 17.39 6.87 18.09 7.66C18.8 8.45 19.31 9.4 19.56 10.43C19.82 11.46 19.82 12.54 19.56 13.57C19.31 14.6 18.8 15.55 18.09 16.34C17.39 17.13 16.5 17.73 15.5 18.1L15.5 20.5C16.99 20.1 18.35 19.31 19.44 18.22C20.54 17.13 21.32 15.77 21.72 14.28C22.12 12.79 22.12 11.21 21.72 9.72C21.32 8.23 20.54 6.87 19.44 5.78C18.35 4.69 16.99 3.9 15.5 3.5Z';
  static const fundo = 'M2 4L22 4L22 20L2 20ZM5 17L19 17L14.5 11L11 15L9 13ZM8 11C8.35 11 8.7 10.91 9 10.73C9.3 10.56 9.56 10.3 9.73 10C9.91 9.7 10 9.35 10 9C10 8.65 9.91 8.3 9.73 8C9.56 7.7 9.3 7.44 9 7.27C8.7 7.09 8.35 7 8 7C7.65 7 7.3 7.09 7 7.27C6.7 7.44 6.44 7.7 6.27 8C6.09 8.3 6 8.65 6 9C6 9.35 6.09 9.7 6.27 10C6.44 10.3 6.7 10.56 7 10.73C7.3 10.91 7.65 11 8 11Z';
  static const comando = 'M7 6L17 6C17.83 6 18.66 6.17 19.42 6.5C20.18 6.83 20.87 7.32 21.43 7.93C21.99 8.54 22.42 9.26 22.7 10.05C22.97 10.84 23.07 11.67 23 12.5C23 17 21 19 19 19C17.2 19 16.5 17.5 15 16L9 16C7.5 17.5 6.8 19 5 19C3 19 1 17 1 12.5C0.93 11.67 1.03 10.84 1.3 10.05C1.58 9.26 2.01 8.54 2.57 7.93C3.13 7.32 3.82 6.83 4.58 6.5C5.34 6.17 6.17 6 7 6ZM6 9.5L6 11.2L4.3 11.2L4.3 13L6 13L6 14.7L7.8 14.7L7.8 13L9.5 13L9.5 11.2L7.8 11.2L7.8 9.5ZM16 13C16.26 13 16.52 12.93 16.75 12.8C16.98 12.67 17.17 12.48 17.3 12.25C17.43 12.02 17.5 11.76 17.5 11.5C17.5 11.24 17.43 10.98 17.3 10.75C17.17 10.52 16.98 10.33 16.75 10.2C16.52 10.07 16.26 10 16 10C15.74 10 15.48 10.07 15.25 10.2C15.02 10.33 14.83 10.52 14.7 10.75C14.57 10.98 14.5 11.24 14.5 11.5C14.5 11.76 14.57 12.02 14.7 12.25C14.83 12.48 15.02 12.67 15.25 12.8C15.48 12.93 15.74 13 16 13ZM19 11.5C19.2 11.5 19.39 11.46 19.56 11.37C19.74 11.29 19.89 11.16 20.02 11.01C20.14 10.86 20.22 10.68 20.27 10.49C20.31 10.3 20.31 10.1 20.27 9.91C20.22 9.72 20.14 9.54 20.02 9.39C19.89 9.24 19.74 9.11 19.56 9.03C19.39 8.94 19.2 8.9 19 8.9C18.77 8.9 18.55 8.96 18.35 9.07C18.15 9.19 17.99 9.35 17.87 9.55C17.76 9.75 17.7 9.97 17.7 10.2C17.7 10.43 17.76 10.65 17.87 10.85C17.99 11.05 18.15 11.21 18.35 11.33C18.55 11.44 18.77 11.5 19 11.5Z';
  static const blocos = 'M2 3L8 3L8 5L12 5L12 3L20 3L20 11L12 11L12 13L8 13L8 11L2 11ZM2 14L8 14L8 16L12 16L12 14L22 14L22 22L2 22Z';
  static const relogio = 'M12 2C10.24 2 8.52 2.46 7 3.34C5.48 4.22 4.22 5.48 3.34 7C2.46 8.52 2 10.24 2 12C2 13.76 2.46 15.48 3.34 17C4.22 18.52 5.48 19.78 7 20.66C8.52 21.54 10.24 22 12 22C13.76 22 15.48 21.54 17 20.66C18.52 19.78 19.78 18.52 20.66 17C21.54 15.48 22 13.76 22 12C22 10.24 21.54 8.52 20.66 7C19.78 5.48 18.52 4.22 17 3.34C15.48 2.46 13.76 2 12 2ZM10.8 6L13.2 6L13.2 11.3L17 13.6L15.8 15.6L10.8 12.6Z';
  static const estrela = 'M12 1L15 9L23 12L15 15L12 23L9 15L1 12L9 9Z';
  static const contato = 'M2 4L14 4L14 10L22 10L22 21L11 21L11 16L2 16Z';
  static const ramo = 'M5 3 L8.5 3 L8.5 11.5 L14.5 11.5 L14.5 7.5 L21 13.2 L14.5 19 L14.5 15 L5 15 Z';
  static const etiqueta = 'M3 6 L14.5 6 L21 12 L14.5 18 L3 18 Z M8 9.6 L5.8 12 L8 14.4 L10.2 12 Z';
  static const camera = 'M3 6.5 L15 6.5 L15 17.5 L3 17.5 Z M16.6 10.6 L21 7.5 L21 16.5 L16.6 13.4 Z';
  static const balao = 'M3.5 4 L20.5 4 L20.5 15.5 L12 15.5 L7 20.5 L7 15.5 L3.5 15.5 Z';
  static const tela = 'M3 4.5 L21 4.5 L21 19.5 L3 19.5 Z M5.4 7 L5.4 13.6 L18.6 13.6 L18.6 7 Z';
  static const lista = 'M4 4.8 L20 4.8 L20 8 L4 8 Z M4 10.4 L20 10.4 L20 13.6 L4 13.6 Z M4 16 L20 16 L20 19.2 L4 19.2 Z';
  static const pilula = 'M8 7 L16 7 C18.8 7 21 9.2 21 12 C21 14.8 18.8 17 16 17 L8 17 C5.2 17 3 14.8 3 12 C3 9.2 5.2 7 8 7 Z';
  static const tiles = 'M4 4 L11.2 4 L11.2 11.2 L4 11.2 Z M12.8 4 L20 4 L20 11.2 L12.8 11.2 Z M4 12.8 L11.2 12.8 L11.2 20 L4 20 Z M12.8 12.8 L20 12.8 L20 20 L12.8 20 Z';
  static const nota = 'M5 3 L19 3 L19 21 L5 21 Z M8 7.4 L8 9.4 L16 9.4 L16 7.4 Z M8 12 L8 14 L16 14 L16 12 Z';
}

class IconeCheio extends StatelessWidget {
  const IconeCheio(this.desenho, {super.key, this.tamanho = 20, required this.cor});
  final String desenho;
  final double tamanho;
  final Color cor;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(tamanho), painter: _PintaCheio(desenho, cor));
}

class _PintaCheio extends CustomPainter {
  _PintaCheio(this.d, this.cor);
  final String d;
  final Color cor;
  static final _lidos = <String, Path>{};

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 24);
    c.drawPath(_lidos[d] ??= caminhoSvg(d)..fillType = PathFillType.evenOdd, Paint()..color = cor);
  }

  @override
  bool shouldRepaint(_PintaCheio o) => o.d != d || o.cor != cor;
}

class Icone extends StatelessWidget {
  const Icone(this.desenho, {super.key, this.tamanho = 24, this.cor, this.cheio = false});
  final String desenho;
  final double tamanho;
  final Color? cor;
  final bool cheio;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(tamanho), painter: _PintaIcone(desenho, cor ?? IconTheme.of(context).color ?? Cores.texto, cheio));
}

class _PintaIcone extends CustomPainter {
  _PintaIcone(this.d, this.cor, this.cheio);
  final String d;
  final Color cor;
  final bool cheio;
  static final _lidos = <String, Path>{};

  @override
  void paint(Canvas c, Size s) {
    final p = _lidos[d] ??= caminhoSvg(d);
    c.scale(s.width / 24);
    if (cheio) c.drawPath(p, Paint()..color = cor);
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = d == Ic.pontos ? 3.2 : 1.9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = cor);
  }

  @override
  bool shouldRepaint(_PintaIcone o) => o.d != d || o.cor != cor || o.cheio != cheio;
}

/// O selo de verificado: cheio, de borda ondulada, com o certo por dentro.
class SeloCheio extends StatelessWidget {
  const SeloCheio({super.key, required this.tamanho, required this.cor, required this.certo});
  final double tamanho;
  final Color cor, certo;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(tamanho), painter: _PintaSelo(cor, certo));
}

class _PintaSelo extends CustomPainter {
  const _PintaSelo(this.cor, this.certo);
  final Color cor, certo;

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 24);
    final p = Path();
    for (var i = 0; i <= 80; i++) {
      final a = i / 80 * 2 * math.pi, r = 10.3 + 0.95 * math.cos(a * 8), x = 12 + r * math.cos(a), y = 12 + r * math.sin(a);
      i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    c.drawPath(p..close(), Paint()..color = cor);
    c.drawPath(Path()..moveTo(7.6, 12.4)..lineTo(10.7, 15.4)..lineTo(16.4, 9.2), Paint()..color = certo..style = PaintingStyle.stroke..strokeWidth = 2.6..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_PintaSelo o) => o.cor != cor || o.certo != certo;
}

/// O passaro da Veyra, foto de quem ainda nao pos a sua.
class Passaro {
  static const fundos = [Color(0xFFA9D8F5), Color(0xFFF6C9A8), Color(0xFFCDBDF2), Color(0xFFBFE8C9), Color(0xFFF5DC95), Color(0xFFF2BBCB)];

  /// A cor depende do nome, para nao mudar entre aberturas.
  static Color fundoDe(String usuario) => fundos[usuario.codeUnits.fold<int>(0, (a, b) => a + b) % fundos.length];

  static final _pecas = [
    ('M8 96C8 76 20 66 38 64L64 66C78 70 86 82 87 96Z', 0xFF16305F),
    ('M50 96C62 92 70 82 71 69C79 74 86 84 87 96Z', 0xFF6BE8BB),
    ('M27 34C18 30 11 23 8 13C19 14 27 17 33 22C31 16 32 11 35 6C43 9 49 14 53 20C70 22 80 33 80 47C80 63 68 73 52 73C34 73 22 62 22 47C22 42 24 38 27 34Z', 0xFF21427F),
    ('M27 34C18 30 11 23 8 13C19 14 27 17 33 22C31 16 32 11 35 6C43 9 49 14 53 20C44 21 34 26 27 34Z', 0xFF2E58A3),
    ('M76 42C84 42 91 46 93 52C86 57 79 58 72 56C75 51 76 47 76 42Z', 0xFF6BE8BB),
  ].map((x) => (caminhoSvg(x.$1), Color(x.$2))).toList();

  static final _pergunta = caminhoSvg('M51 53.1Q49.3 53.1 48.6 52.6Q47.8 52.1 47.7 51.4Q47.5 50.6 47.5 49.8L47.5 48Q47.5 46.6 48 45.8Q48.6 45 49.4 44.4Q50.3 43.9 51.2 43.5Q52.2 43.1 53 42.6Q53.9 42.1 54.4 41.4Q55 40.6 55 39.3Q55 37.5 53.9 36.5Q52.9 35.6 50.7 35.6Q49.7 35.6 49 35.9Q48.2 36.2 47.8 36.6Q47.3 37.1 47.1 37.6Q46.7 38.8 46.2 39.5Q45.6 40.2 44.8 40.4Q44 40.5 42.7 40Q41.3 39.5 40.7 38.9Q40 38.4 40 37.6Q39.9 36.9 40.3 35.7Q40.4 35.3 40.8 34.5Q41.2 33.6 41.9 32.7Q42.6 31.7 43.8 30.8Q45 29.9 46.7 29.2Q48.4 28.6 50.7 28.6Q54 28.6 56.5 30Q59 31.4 60.4 33.8Q61.8 36.1 61.8 39.2Q61.8 41.2 61.2 42.8Q60.6 44.3 59.7 45.4Q58.7 46.5 57.7 47.2Q56.6 47.8 55.7 48.2Q54.8 48.6 54.2 48.8L54.6 48.1L54.6 50.1Q54.6 50.9 54.4 51.6Q54.2 52.3 53.4 52.7Q52.7 53.1 51 53.1ZM50.9 64.5Q48.4 64.5 47.6 63.5Q46.8 62.6 46.8 60.4Q46.8 59.5 47 58.5Q47.2 57.5 48 57Q48.9 56.4 50.9 56.4Q53.5 56.4 54.2 57.3Q55 58.2 55 60.5Q55 61.4 54.9 62.3Q54.7 63.2 53.8 63.9Q52.9 64.5 50.9 64.5Z');

  /// [semCara]: a foto de quem ainda nao escolheu a sua, com um ? no lugar da cara.
  static void pintar(Canvas c, double lado, Color fundo, {bool semCara = false}) {
    c.save();
    c.scale(lado / 96);
    c.drawRect(const Rect.fromLTWH(0, 0, 96, 96), Paint()..color = fundo);
    for (final (p, cor) in _pecas.take(semCara ? 4 : 5)) {
      c.drawPath(p, Paint()..color = cor);
    }
    if (semCara) {
      c.drawPath(_pergunta, Paint()..color = Colors.white);
      return c.restore();
    }
    c.drawOval(Rect.fromCenter(center: const Offset(60, 44), width: 14.4, height: 20), Paint()..color = Colors.white);
    c.drawOval(Rect.fromCenter(center: const Offset(62.2, 45.5), width: 7.2, height: 11.2), Paint()..color = const Color(0xFF0E1B36));
    c.drawCircle(const Offset(63.4, 42.6), 1.5, Paint()..color = Colors.white);
    c.restore();
  }
}

class PintaPassaro extends CustomPainter {
  const PintaPassaro(this.fundo, {this.semCara = false});
  final Color fundo;
  final bool semCara;

  @override
  void paint(Canvas c, Size s) => Passaro.pintar(c, s.width, fundo, semCara: semCara);

  @override
  bool shouldRepaint(PintaPassaro o) => o.fundo != fundo || o.semCara != semCara;
}
