cmake_minimum_required(VERSION 3.20)
project(tahoe-finder CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_AUTOMOC ON)
find_package(ECM REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets Qml Quick QuickControls2 DBus)
find_package(KF6 REQUIRED COMPONENTS KIO Solid DBusAddons CoreAddons WindowSystem Service)
qt_policy(SET QTP0001 NEW)
set_source_files_properties(qml/Tema.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
add_executable(tahoe-finder main.cpp)
qt_add_qml_module(tahoe-finder URI Finder VERSION 1.0 NO_PLUGIN
  SOURCES carpeta.h carpeta.cpp archivos.h archivos.cpp
  RESOURCES iconos/lateral.svg iconos/mas.svg iconos/galeria.svg
  QML_FILES qml/Tema.qml qml/Ventana.qml qml/Pestana.qml qml/Pestanas.qml qml/Lateral.qml qml/Semaforo.qml qml/Barra.qml qml/Boton.qml qml/VistaIconos.qml qml/VistaLista.qml
            qml/VistaColumnas.qml qml/VistaGaleria.qml qml/Icono.qml qml/Nombre.qml qml/Agarre.qml qml/Fondo.qml qml/VistaRapida.qml qml/VistaPdf.qml qml/VistaMedio.qml qml/Menus.qml qml/IrA.qml)
target_include_directories(tahoe-finder PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(tahoe-finder PRIVATE Qt6::Widgets Qt6::Quick Qt6::QuickControls2 Qt6::DBus KF6::KIOCore KF6::KIOGui KF6::KIOWidgets
  KF6::KIOFileWidgets KF6::Solid KF6::DBusAddons KF6::CoreAddons KF6::WindowSystem KF6::Service)
install(TARGETS tahoe-finder DESTINATION bin)
