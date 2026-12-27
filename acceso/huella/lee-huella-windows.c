/* 10 toques contra lo que haya en el chip (ff 03), con el arranque del driver de Windows. No registra, no borra, no toma imagenes.
   Si reconoce, guarda el identificador de esa huella (ff 12) en un fichero solo para root. */
#include <libusb-1.0/libusb.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
static libusb_device_handle *h;
static double t(void){struct timespec z;clock_gettime(CLOCK_MONOTONIC,&z);return z.tv_sec+z.tv_nsec/1e9;}
static int man(const unsigned char *o,int k){int n;return libusb_bulk_transfer(h,1,(unsigned char*)o,k,&n,2000);}
static int lee(int ep,unsigned char *r,int k,int ms){int n=0;memset(r,0,k);int e=libusb_bulk_transfer(h,ep,r,k,&n,ms);return e?e:n;}
static int cmd(const unsigned char *o,int k){unsigned char r[2];if(man(o,k)||lee(0x83,r,2,2000)!=2||r[0]!=0x40)return -1;return r[1];}
static const unsigned char AB[]={0x40,0xff,2},CAL[]={0x40,0xff,0},MO[]={0x40,0xff,0x14,0},CU[]={0x40,0xff,4},ID[]={0x40,0xff,3};
int main(int c,char **v){
  int solo=c>1,N=solo?1:10,ok=0,no=0,mal=0,mudo=0;unsigned char r[70];setvbuf(stdout,0,_IONBF,0);umask(077);
  if(system("systemctl stop fprintd")){}
  libusb_init(NULL);h=libusb_open_device_with_vid_pid(NULL,0x04f3,0x0c4c);
  if(!h){puts("No puedo abrir el lector: ejecútalo con sudo.");return 1;}
  if(libusb_claim_interface(h,0)){puts("El lector está ocupado: cierra Huella.");return 1;}
  man(AB,3);while(lee(0x84,r,2,20)>0);while(lee(0x83,r,2,20)>0);
  int a=cmd(CAL,3),b=cmd(MO,4),n=cmd(CU,3);printf("Lector listo (%d %d), huellas guardadas: %d\n",a,b,n);
  if(a!=3||b||n<1){puts("El lector no está como espero. No hace falta que toques.");return 1;}
  FILE *L=fopen(solo?"/dev/null":"/tmp/huella-windows.txt","w");if(!L)return 1;if(!solo)chmod("/tmp/huella-windows.txt",0644);
  if(!solo)puts("\nToca el lector 10 veces con el índice derecho, el que registraste en Windows.\nUn segundo cada vez, y levanta el dedo del todo.\n");
  for(int i=1;i<=N;i++){
    printf("%2d de %d) Toca: ",i,N);double z=t();man(ID,3);int e=lee(0x84,r,2,solo?1500:15000);
    if(e!=2){man(AB,3);puts("sin respuesta");fprintf(L,"%d sin_respuesta %.2f\n",i,t()-z);if(++mudo>=2)break;continue;}
    mudo=0;int x=r[1];fprintf(L,"%d %02x %.2f\n",i,x,t()-z);fflush(L);
    if(x<0x32){ok++;puts("RECONOCIDO");unsigned char q[4]={0x40,0xff,0x12,(unsigned char)x},d[70];man(q,4);int k=lee(0x83,d,70,2000);
      fprintf(L,"  hueco %d, datos %d bytes\n",x,k);
      if(k>2){FILE *g=fopen("/root/huella-windows.bin","wb");if(g){fputc(x,g);fwrite(d,1,k,g);fclose(g);}}}
    else if(x==0xfd){no++;puts("no lo reconoce");}
    else{mal++;puts(x==0xfb?"mal leído (sucio)":x==0xfe?"mal leído (cubre poco)":"mal leído");}
    usleep(800000);}
  man(AB,3);printf("\nReconocido %d, no reconocido %d, mal leído %d.\n",ok,no,mal);
  fprintf(L,"total %d %d %d\n",ok,no,mal);fclose(L);libusb_release_interface(h,0);libusb_close(h);return 0;}
