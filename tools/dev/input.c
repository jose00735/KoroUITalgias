#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <wayland-client.h>
#include "fi.h"
static struct org_kde_kwin_fake_input *f;
static void g(void*d,struct wl_registry*r,uint32_t n,const char*i,uint32_t v){ if(!strcmp(i,"org_kde_kwin_fake_input")) f=wl_registry_bind(r,n,&org_kde_kwin_fake_input_interface,v<4?v:4); }
static void gr(void*d,struct wl_registry*r,uint32_t n){}
static const struct wl_registry_listener L={g,gr};
int main(int c,char**v){ struct wl_display*d=wl_display_connect(0); if(!d)return 1; struct wl_registry*r=wl_display_get_registry(d); wl_registry_add_listener(r,&L,0); wl_display_roundtrip(d); if(!f){puts("no fake input");return 2;}
 org_kde_kwin_fake_input_authenticate(f,"test","isolated test"); wl_display_roundtrip(d);
 for(int i=1;i<c;i++){ char o=*v[i];
  if(o=='m'){org_kde_kwin_fake_input_pointer_motion_absolute(f,wl_fixed_from_int(atoi(v[i+1])),wl_fixed_from_int(atoi(v[i+2])));i+=2;}
  else if(o=='s') usleep(1000*atoi(v[++i]));
  else if(o=='k'){int q=atoi(v[++i]);org_kde_kwin_fake_input_keyboard_key(f,q,1);wl_display_roundtrip(d);usleep(20000);org_kde_kwin_fake_input_keyboard_key(f,q,0);}
  else if(o=='p'||o=='u') org_kde_kwin_fake_input_button(f,272,o=='p');
  else {int b=o=='r'?273:272;org_kde_kwin_fake_input_button(f,b,1);wl_display_roundtrip(d);usleep(60000);org_kde_kwin_fake_input_button(f,b,0);}
  wl_display_roundtrip(d);usleep(50000);} return 0; }
