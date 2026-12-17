output "instance_id" {
  value = aws_instance.bastion.id
}

output "public_ip" {
  value = aws_eip.bastion.public_ip
}

output "security_group_id" {
  value = aws_security_group.bastion.id
}

output "root_volume_id" {
  description = "Bastion root EBS volume ID"
  value       = aws_instance.bastion.root_block_device[0].volume_id
}
