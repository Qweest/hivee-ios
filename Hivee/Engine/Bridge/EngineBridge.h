// Engine C declarations adapted from SimpleX Chat, copyright SimpleX Chat contributors.
#ifndef HIVEE_ENGINE_BRIDGE_H
#define HIVEE_ENGINE_BRIDGE_H
#include <TargetConditionals.h>
#if TARGET_OS_IOS
#include <stdint.h>
void hivee_haskell_init(void);
void hivee_haskell_init_extension(void);
typedef void *hivee_chat_ctrl;
extern char *chat_migrate_init_key(char *, char *, int, char *, int, hivee_chat_ctrl *);
extern char *chat_send_cmd_retry(hivee_chat_ctrl, char *, int);
extern char *chat_recv_msg_wait(hivee_chat_ctrl, int);
extern char *chat_close_store(hivee_chat_ctrl);
extern char *chat_reopen_store(hivee_chat_ctrl);
#endif
#endif
